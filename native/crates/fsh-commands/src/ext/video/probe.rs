//! What an ffmpeg program is: its version line and its video encoders, read once per program file, and whether a
//! hardware H.264 encoder it lists really opens on this machine.

use std::collections::{BTreeMap, BTreeSet};
use std::io::Read;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::{Arc, Mutex};
use std::time::{Duration, Instant, SystemTime};

/// One ffmpeg program as probed.
#[derive(Debug)]
pub(crate) struct Probe {
    pub version: String,
    pub encoders: BTreeSet<String>,
    pub configuration: String,
    hardware: Mutex<BTreeMap<String, bool>>,
}

type Key = (PathBuf, Option<SystemTime>, u64);

static PROBES: Mutex<BTreeMap<Key, Arc<Probe>>> = Mutex::new(BTreeMap::new());

/// Runs `program args`, waiting at most `limit`; answers the exit status's success, stdout and stderr.
pub(crate) fn run(program: &Path, args: &[&str], limit: Duration) -> Result<(bool, String, String), String> {
    let mut child = Command::new(program)
        .args(args)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| format!("{} could not be started: {e}", program.display()))?;
    let mut out = child.stdout.take();
    let mut err = child.stderr.take();
    let reader = std::thread::spawn(move || {
        let mut s = String::new();
        if let Some(o) = out.as_mut() {
            let _ = o.read_to_string(&mut s);
        }
        s
    });
    let err_reader = std::thread::spawn(move || {
        let mut s = String::new();
        if let Some(e) = err.as_mut() {
            let _ = e.read_to_string(&mut s);
        }
        s
    });
    let t0 = Instant::now();
    let status = loop {
        match child.try_wait() {
            Ok(Some(s)) => break Some(s),
            Ok(None) if t0.elapsed() > limit => {
                let _ = child.kill();
                let _ = child.wait();
                break None;
            }
            Ok(None) => std::thread::sleep(Duration::from_millis(20)),
            Err(e) => return Err(format!("{} could not be waited for: {e}", program.display())),
        }
    };
    let stdout = reader.join().unwrap_or_default();
    let stderr = err_reader.join().unwrap_or_default();
    match status {
        Some(s) => Ok((s.success(), stdout, stderr)),
        None => Err(format!("{} did not answer within {} s", program.display(), limit.as_secs())),
    }
}

fn parse_encoders(listing: &str) -> BTreeSet<String> {
    listing
        .lines()
        .skip_while(|l| !l.trim_start().starts_with("------"))
        .skip(1)
        .filter_map(|l| {
            let mut words = l.split_whitespace();
            let flags = words.next()?;
            let name = words.next()?;
            flags.starts_with('V').then(|| name.to_string())
        })
        .collect()
}

/// The probe of `program`, made once per program file (path, modification time and size).
pub(crate) fn probe(program: &Path) -> Result<Arc<Probe>, String> {
    let meta = std::fs::metadata(program).map_err(|e| format!("{} cannot be read: {e}", program.display()))?;
    let key = (program.to_path_buf(), meta.modified().ok(), meta.len());
    if let Some(p) = PROBES.lock().unwrap_or_else(|p| p.into_inner()).get(&key) {
        return Ok(Arc::clone(p));
    }
    let (ok, version_text, err) = run(program, &["-hide_banner", "-version"], Duration::from_secs(20))?;
    if !ok {
        return Err(format!("{} -version failed: {}", program.display(), tail(&err, 300)));
    }
    let first = version_text.lines().next().unwrap_or("").trim();
    let version = first.strip_prefix("ffmpeg version ").and_then(|v| v.split_whitespace().next()).unwrap_or(first).to_string();
    let configuration = version_text
        .lines()
        .find_map(|l| l.trim().strip_prefix("configuration:"))
        .unwrap_or("")
        .trim()
        .to_string();
    let (ok, listing, err) = run(program, &["-hide_banner", "-encoders"], Duration::from_secs(20))?;
    if !ok {
        return Err(format!("{} -encoders failed: {}", program.display(), tail(&err, 300)));
    }
    let p = Arc::new(Probe { version, encoders: parse_encoders(&listing), configuration, hardware: Mutex::new(BTreeMap::new()) });
    PROBES.lock().unwrap_or_else(|p| p.into_inner()).insert(key, Arc::clone(&p));
    Ok(p)
}

/// The last `max` bytes of ffmpeg's messages, on a character boundary, trimmed.
pub(crate) fn tail(text: &str, max: usize) -> String {
    let t = text.trim();
    let mut start = t.len().saturating_sub(max);
    while !t.is_char_boundary(start) {
        start += 1;
    }
    t[start..].trim().to_string()
}

impl Probe {
    /// True when ffmpeg lists `encoder`.
    pub(crate) fn has(&self, encoder: &str) -> bool {
        self.encoders.contains(encoder)
    }

    /// True when the listed hardware encoder opens and encodes two small frames here (tested once per program).
    pub(crate) fn hardware_works(&self, program: &Path, encoder: &str) -> bool {
        if !self.has(encoder) {
            return false;
        }
        if let Some(ok) = self.hardware.lock().unwrap_or_else(|p| p.into_inner()).get(encoder) {
            return *ok;
        }
        let mut args: Vec<String> = vec!["-hide_banner".into(), "-loglevel".into(), "error".into()];
        args.extend(super::encoders::device_args(encoder));
        args.extend(["-f", "lavfi", "-i", "color=c=gray:s=256x256:r=10:d=0.3", "-frames:v", "2"].map(String::from));
        args.extend(super::encoders::hardware_filter(encoder).into_iter().flat_map(|f| ["-vf".to_string(), f]));
        args.extend(["-c:v", encoder, "-b:v", "1M", "-f", "null", "-"].map(String::from));
        let refs: Vec<&str> = args.iter().map(String::as_str).collect();
        let ok = matches!(run(program, &refs, Duration::from_secs(20)), Ok((true, _, _)));
        self.hardware.lock().unwrap_or_else(|p| p.into_inner()).insert(encoder.to_string(), ok);
        ok
    }
}
