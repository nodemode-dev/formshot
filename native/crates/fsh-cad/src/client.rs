use crate::error::{CadError, Result};
use crate::locate::Located;
use fsh_io::Watch;
use serde_json::{json, Map, Value};
use std::io::{BufRead, BufReader, Read, Write};
use std::process::{Child, ChildStdin, Command, Stdio};
use std::collections::VecDeque;
use std::sync::mpsc::{self, Receiver, RecvTimeoutError};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

/// Protocol version this client speaks (the worker's `hello` reports it).
pub const PROTOCOL: u64 = 2;
/// Longest reply line accepted, in bytes.
pub const MAX_LINE: u64 = 256 << 20;
const POLL: Duration = Duration::from_millis(40);

enum Line {
    Text(Vec<u8>),
    TooLong,
    Closed(String),
}

/// What the worker said to `hello`.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Hello {
    /// OpenCascade version.
    pub occt: String,
    /// Protocol version (0 when the worker does not say).
    pub protocol: u64,
    /// Methods the worker answers.
    pub methods: Vec<String>,
    /// The whole reply.
    pub raw: Value,
}

impl Hello {
    /// True when the worker lists `method`.
    pub fn has(&self, method: &str) -> bool {
        self.methods.iter().any(|m| m == method)
    }
}

/// A running worker; dropping it asks the worker to stop and kills it if it does not.
pub struct Worker {
    child: Child,
    stdin: Option<ChildStdin>,
    lines: Receiver<Line>,
    next: u64,
    hello: Hello,
    errors: Arc<Mutex<VecDeque<String>>>,
}

const KEPT_ERROR_LINES: usize = 6;

fn spawn_error_tail(err: impl Read + Send + 'static) -> Arc<Mutex<VecDeque<String>>> {
    let tail = Arc::new(Mutex::new(VecDeque::new()));
    let keep = tail.clone();
    thread::Builder::new()
        .name("cad-worker-stderr".into())
        .spawn(move || {
            let mut reader = BufReader::new(err);
            let mut buf = Vec::new();
            loop {
                buf.clear();
                match reader.by_ref().take(64 << 10).read_until(b'\n', &mut buf) {
                    Ok(0) | Err(_) => return,
                    Ok(_) => {
                        let line: String = String::from_utf8_lossy(&buf).trim().chars().filter(|c| !c.is_control()).take(300).collect();
                        if line.is_empty() {
                            continue;
                        }
                        if let Ok(mut t) = keep.lock() {
                            if t.len() == KEPT_ERROR_LINES {
                                t.pop_front();
                            }
                            t.push_back(line);
                        }
                    }
                }
            }
        })
        .ok();
    tail
}

fn spawn_reader(out: impl Read + Send + 'static) -> Receiver<Line> {
    let (tx, rx) = mpsc::channel();
    thread::Builder::new()
        .name("cad-worker-reader".into())
        .spawn(move || {
            let mut reader = BufReader::new(out);
            loop {
                let mut buf = Vec::new();
                match reader.by_ref().take(MAX_LINE + 1).read_until(b'\n', &mut buf) {
                    Ok(0) => {
                        let _ = tx.send(Line::Closed("its output ended".into()));
                        return;
                    }
                    Ok(_) if buf.len() as u64 > MAX_LINE => {
                        let _ = tx.send(Line::TooLong);
                        return;
                    }
                    Ok(_) => {
                        if tx.send(Line::Text(buf)).is_err() {
                            return;
                        }
                    }
                    Err(e) => {
                        let _ = tx.send(Line::Closed(e.to_string()));
                        return;
                    }
                }
            }
        })
        .ok();
    rx
}

impl Worker {
    /// Starts the worker and waits for its `hello` (at most `timeout`), honouring the watch's cancel flag.
    pub fn start(located: &Located, timeout: Duration, watch: Option<&Watch>) -> Result<Worker> {
        let (program, args) = located.command.split_first().ok_or_else(|| CadError::Start("empty command".into()))?;
        let mut cmd = Command::new(program);
        cmd.args(args).stdin(Stdio::piped()).stdout(Stdio::piped()).stderr(Stdio::piped());
        if let Some(dir) = located.path.parent() {
            cmd.current_dir(dir);
        }
        let mut child = cmd.spawn().map_err(|e| CadError::Start(format!("{}: {e}", located.path.display())))?;
        let stdin = child.stdin.take();
        let Some(stdout) = child.stdout.take() else {
            let _ = child.kill();
            let _ = child.wait();
            return Err(CadError::Start("no output pipe".into()));
        };
        let errors = child.stderr.take().map(spawn_error_tail).unwrap_or_default();
        let lines = spawn_reader(stdout);
        let mut worker = Worker { child, stdin, lines, next: 1, hello: Hello::default(), errors };
        let raw = worker.call("hello", json!({}), timeout, watch)?;
        let methods = raw
            .get("methods")
            .and_then(Value::as_array)
            .map(|a| a.iter().filter_map(Value::as_str).map(str::to_string).collect())
            .unwrap_or_default();
        let protocol = raw.get("protocol").and_then(Value::as_u64).unwrap_or(0);
        let occt = raw.get("occt").and_then(Value::as_str).unwrap_or("unknown").to_string();
        if protocol != 0 && protocol != PROTOCOL {
            return Err(CadError::Protocol(format!("it speaks protocol {protocol}, FormShot speaks {PROTOCOL}")));
        }
        worker.hello = Hello { occt, protocol, methods, raw };
        Ok(worker)
    }

    /// What `hello` answered.
    pub fn hello(&self) -> &Hello {
        &self.hello
    }

    fn kill(&mut self) {
        self.stdin = None;
        let _ = self.child.kill();
        let _ = self.child.wait();
    }

    fn exit_note(&mut self) -> String {
        let until = Instant::now() + Duration::from_millis(500);
        let status = loop {
            match self.child.try_wait() {
                Ok(Some(s)) => break format!("{s}"),
                Ok(None) if Instant::now() < until => thread::sleep(Duration::from_millis(10)),
                _ => break "it closed its output".into(),
            }
        };
        thread::sleep(Duration::from_millis(50));
        let tail: Vec<String> = self.errors.lock().map(|t| t.iter().cloned().collect()).unwrap_or_default();
        match tail.last() {
            Some(last) => format!("{status}; it last said: {last}"),
            None => status,
        }
    }

    /// Sends one request and waits for its answer; on cancel or timeout the worker is killed.
    pub fn call(&mut self, method: &str, params: Value, timeout: Duration, watch: Option<&Watch>) -> Result<Value> {
        let id = self.next;
        self.next += 1;
        let mut line = serde_json::to_vec(&json!({"id": id, "method": method, "params": params}))
            .map_err(|e| CadError::Protocol(format!("request could not be encoded: {e}")))?;
        line.push(b'\n');
        let sent = match self.stdin.as_mut() {
            Some(w) => w.write_all(&line).and_then(|_| w.flush()),
            None => Err(std::io::Error::other("the worker was stopped")),
        };
        if let Err(e) = sent {
            let note = self.exit_note();
            self.kill();
            return Err(CadError::Exited(format!("{method} could not be sent ({e}; {note})")));
        }
        let deadline = Instant::now() + timeout;
        loop {
            if watch.is_some_and(Watch::is_cancelled) {
                self.kill();
                return Err(CadError::Cancelled);
            }
            let now = Instant::now();
            if now >= deadline {
                self.kill();
                return Err(CadError::Timeout(format!("{method} took longer than {} s; the worker was stopped", timeout.as_secs())));
            }
            let text = match self.lines.recv_timeout(POLL.min(deadline - now)) {
                Ok(Line::Text(t)) => t,
                Ok(Line::TooLong) => {
                    self.kill();
                    return Err(CadError::Protocol(format!("a reply to {method} is longer than {MAX_LINE} bytes")));
                }
                Ok(Line::Closed(why)) => {
                    let note = self.exit_note();
                    self.kill();
                    return Err(CadError::Exited(format!("while answering {method} ({why}; {note})")));
                }
                Err(RecvTimeoutError::Timeout) => continue,
                Err(RecvTimeoutError::Disconnected) => {
                    let note = self.exit_note();
                    self.kill();
                    return Err(CadError::Exited(format!("while answering {method} ({note})")));
                }
            };
            let Ok(Value::Object(reply)) = serde_json::from_slice::<Value>(&text) else { continue };
            if reply.get("id").and_then(Value::as_u64) != Some(id) {
                continue;
            }
            return answer(method, reply);
        }
    }

    /// Asks the worker to stop, waits briefly, then kills it.
    pub fn shutdown(mut self) {
        let _ = self.call("shutdown", json!({}), Duration::from_secs(3), None);
        self.stop_now();
    }

    fn stop_now(&mut self) {
        self.stdin = None;
        let until = Instant::now() + Duration::from_secs(2);
        while Instant::now() < until {
            if let Ok(Some(_)) = self.child.try_wait() {
                return;
            }
            thread::sleep(Duration::from_millis(20));
        }
        self.kill();
    }
}

fn answer(method: &str, mut reply: Map<String, Value>) -> Result<Value> {
    if let Some(err) = reply.get("error") {
        let msg = err
            .get("message")
            .and_then(Value::as_str)
            .map(str::to_string)
            .unwrap_or_else(|| format!("{method} failed without a message"));
        return Err(CadError::Worker(msg));
    }
    reply.remove("result").ok_or_else(|| CadError::Protocol(format!("the reply to {method} has neither result nor error")))
}

impl Drop for Worker {
    fn drop(&mut self) {
        if matches!(self.child.try_wait(), Ok(None)) {
            self.stop_now();
        }
    }
}
