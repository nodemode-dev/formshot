//! Farm connections (contract A): the X25519 and HKDF handshake bound to the farm token, then
//! ChaCha20-Poly1305 records per direction with counter nonces. A connection splits into a sender and
//! a receiver so one thread can send while another waits for the peer.

mod handshake;
mod record;

use crate::msg::Message;
use crate::token::Token;
use crate::{FarmError, Result};
use sha2::{Digest, Sha256};
use std::fs::{self, File, OpenOptions};
use std::io::{ErrorKind, Read, Write};
use std::net::{IpAddr, Shutdown, SocketAddr, TcpStream, ToSocketAddrs};
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::Arc;
use std::time::Duration;

/// How long a record already begun, or a write, may stall before the connection closes.
const STALL: Duration = Duration::from_secs(120);

pub const MAGIC: &[u8; 8] = b"FSHFARM1";
/// Largest header record (JSON).
pub const MAX_HEADER: usize = 1 << 20;
/// Largest payload chunk record.
pub const MAX_CHUNK: usize = 1 << 20;
/// Largest payload.
pub const MAX_PAYLOAD: u64 = 4 << 30;
/// Time a peer has to finish the handshake.
pub const HANDSHAKE_TIMEOUT: Duration = Duration::from_secs(10);

#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Role {
    Dispatcher,
    Worker,
}

impl Role {
    pub fn byte(self) -> u8 {
        match self {
            Role::Dispatcher => b'D',
            Role::Worker => b'W',
        }
    }
}

/// What a payload is sent from.
pub enum Outgoing<'a> {
    None,
    Bytes(&'a [u8]),
    /// A file sent as it is read; its length is taken when sending starts.
    File(&'a Path),
}

/// A payload that arrived: written to a part file in the receiver's spool folder, its length and SHA-256 checked
/// against the end record. The caller moves or removes the file.
#[derive(Debug)]
pub struct Arrived {
    pub path: PathBuf,
    pub len: u64,
    pub sha256: [u8; 32],
}

/// One message as it arrived.
#[derive(Debug)]
pub struct Incoming {
    pub message: Message,
    /// Some for `bundle` and `result`, None for every other message.
    pub payload: Option<Arrived>,
}

/// An authenticated connection before it is split.
pub struct Connection {
    stream: TcpStream,
    keys: handshake::Keys,
}

impl Connection {
    /// Connects to a worker (`host:port`, port 7740 when absent) and shakes hands as the dispatcher.
    pub fn connect(address: &str, token: &Token, timeout: Duration) -> Result<Connection> {
        let timeout = if timeout.is_zero() { HANDSHAKE_TIMEOUT } else { timeout };
        let mut last = None;
        for at in resolve(address)? {
            match TcpStream::connect_timeout(&at, timeout) {
                Ok(stream) => return Connection::shake(stream, Role::Dispatcher, token),
                Err(e) => last = Some(e),
            }
        }
        Err(last.map(FarmError::Io).unwrap_or_else(|| FarmError::Invalid(format!("{address} names no reachable address"))))
    }

    /// Shakes hands on a stream a worker accepted.
    pub fn accept(stream: TcpStream, token: &Token) -> Result<Connection> {
        Connection::shake(stream, Role::Worker, token)
    }

    fn shake(mut stream: TcpStream, role: Role, token: &Token) -> Result<Connection> {
        let shaken = stream
            .set_nodelay(true)
            .and_then(|_| stream.set_read_timeout(Some(HANDSHAKE_TIMEOUT)))
            .and_then(|_| stream.set_write_timeout(Some(HANDSHAKE_TIMEOUT)))
            .map_err(FarmError::Io)
            .and_then(|_| handshake::shake(&mut stream, role, token))
            .and_then(|keys| {
                stream.set_read_timeout(None)?;
                stream.set_write_timeout(Some(STALL))?;
                Ok(keys)
            });
        match shaken {
            Ok(keys) => Ok(Connection { stream, keys }),
            Err(e) => {
                let _ = stream.shutdown(Shutdown::Both);
                Err(e)
            }
        }
    }

    /// The peer's address as text.
    pub fn peer(&self) -> String {
        self.stream.peer_addr().map(|a| a.to_string()).unwrap_or_default()
    }

    /// Splits into the two directions. Payloads that arrive go to part files in `spool`.
    pub fn split(self, spool: &Path) -> Result<(Sender, Receiver)> {
        let fail = |e: std::io::Error| {
            let _ = self.stream.shutdown(Shutdown::Both);
            FarmError::Io(e)
        };
        fs::create_dir_all(spool).map_err(fail)?;
        let reading = self.stream.try_clone().map_err(fail)?;
        let closed = Arc::new(AtomicBool::new(false));
        let sender = Sender {
            stream: self.stream,
            seal: record::Direction::new(&self.keys.send),
            buf: Vec::with_capacity(4 + record::MAX_RECORD),
            chunk: Vec::new(),
            closed: closed.clone(),
        };
        let receiver = Receiver {
            stream: reading,
            open: record::Direction::new(&self.keys.recv),
            buf: Vec::with_capacity(record::MAX_RECORD),
            spool: spool.to_path_buf(),
            closed,
            timeout: None,
        };
        Ok((sender, receiver))
    }
}

/// The sending direction. Sending after a failure, or past the counter's end, is an error and closes the connection.
pub struct Sender {
    stream: TcpStream,
    seal: record::Direction,
    buf: Vec<u8>,
    chunk: Vec<u8>,
    closed: Arc<AtomicBool>,
}

enum Source<'a> {
    None,
    Bytes(&'a [u8]),
    File(File, u64),
}

impl Sender {
    /// Sends one message; a payload is required exactly when `message.carries_payload()`.
    pub fn send(&mut self, message: &Message, payload: Outgoing<'_>) -> Result<()> {
        if self.closed.load(Ordering::SeqCst) {
            return Err(closed());
        }
        let header = message.encode();
        if header.is_empty() || header.len() > MAX_HEADER {
            return Err(FarmError::Invalid(format!("a {} header is larger than {} bytes", message.kind(), MAX_HEADER)));
        }
        let source = match (message.carries_payload(), payload) {
            (false, Outgoing::None) => Source::None,
            (true, Outgoing::Bytes(b)) => Source::Bytes(b),
            (true, Outgoing::File(p)) => {
                let file = File::open(p)?;
                let len = file.metadata()?.len();
                Source::File(file, len)
            }
            (true, Outgoing::None) => return Err(FarmError::Invalid(format!("a {} message needs a payload", message.kind()))),
            (false, _) => return Err(FarmError::Invalid(format!("a {} message carries no payload", message.kind()))),
        };
        let len = match &source {
            Source::None => 0,
            Source::Bytes(b) => b.len() as u64,
            Source::File(_, n) => *n,
        };
        if len > MAX_PAYLOAD {
            return Err(FarmError::Invalid(format!("a payload of {len} bytes is larger than {MAX_PAYLOAD} bytes")));
        }
        if let Message::Bundle { size, .. } = message {
            if *size != len {
                return Err(FarmError::Invalid(format!("a bundle of {len} bytes says its size is {size}")));
            }
        }
        let sent = self.write(record::HEADER, &header).and_then(|_| self.payload(source, len));
        if sent.is_err() {
            self.shutdown();
        }
        sent
    }

    fn payload(&mut self, source: Source<'_>, len: u64) -> Result<()> {
        let mut hash = Sha256::new();
        match source {
            Source::None => return Ok(()),
            Source::Bytes(bytes) => {
                for piece in bytes.chunks(MAX_CHUNK) {
                    hash.update(piece);
                    self.write(record::CHUNK, piece)?;
                }
            }
            Source::File(file, _) => {
                let mut chunk = std::mem::take(&mut self.chunk);
                chunk.resize(MAX_CHUNK, 0);
                let mut reader = file.take(len);
                let mut sent = 0u64;
                let outcome = loop {
                    let mut got = 0;
                    while got < MAX_CHUNK {
                        match reader.read(&mut chunk[got..]) {
                            Ok(0) => break,
                            Ok(n) => got += n,
                            Err(e) if e.kind() == ErrorKind::Interrupted => {}
                            Err(e) => return Err(FarmError::Io(e)),
                        }
                    }
                    if got == 0 {
                        break Ok(());
                    }
                    hash.update(&chunk[..got]);
                    sent += got as u64;
                    if let Err(e) = self.write(record::CHUNK, &chunk[..got]) {
                        break Err(e);
                    }
                };
                self.chunk = chunk;
                outcome?;
                if sent != len {
                    return Err(FarmError::Invalid("a payload file changed size while it was sent".into()));
                }
            }
        }
        let mut end = [0u8; record::END_DATA];
        end[..8].copy_from_slice(&len.to_be_bytes());
        end[8..].copy_from_slice(&hash.finalize());
        self.write(record::END, &end)
    }

    fn write(&mut self, kind: u8, data: &[u8]) -> Result<()> {
        self.seal.seal(kind, data, &mut self.buf)?;
        self.stream.write_all(&self.buf).map_err(FarmError::Io)
    }

    /// Closes both directions of the socket (the receiver's `recv` then ends with an error).
    pub fn shutdown(&self) {
        self.closed.store(true, Ordering::SeqCst);
        let _ = self.stream.shutdown(Shutdown::Both);
    }
}

/// The receiving direction.
pub struct Receiver {
    stream: TcpStream,
    open: record::Direction,
    buf: Vec<u8>,
    spool: PathBuf,
    closed: Arc<AtomicBool>,
    timeout: Option<Duration>,
}

enum Fault {
    Idle(std::io::Error),
    Fatal(FarmError),
}

impl From<FarmError> for Fault {
    fn from(e: FarmError) -> Self {
        Fault::Fatal(e)
    }
}

impl Receiver {
    /// Waits for the next message (and its payload). A broken record, tag or counter closes the connection.
    /// When the timeout passes before the first byte of a message, the error is `FarmError::Io` of kind
    /// `TimedOut` and the connection stays open; every other error closes it.
    pub fn recv(&mut self) -> Result<Incoming> {
        if self.closed.load(Ordering::SeqCst) {
            return Err(closed());
        }
        match self.message() {
            Ok(incoming) => Ok(incoming),
            Err(Fault::Idle(_)) => Err(FarmError::Io(std::io::Error::new(ErrorKind::TimedOut, "no message arrived within the receive timeout"))),
            Err(Fault::Fatal(e)) => {
                self.closed.store(true, Ordering::SeqCst);
                let _ = self.stream.shutdown(Shutdown::Both);
                Err(e)
            }
        }
    }

    /// How long `recv` waits for a record before it fails; None waits for ever.
    pub fn set_timeout(&mut self, timeout: Option<Duration>) -> Result<()> {
        if timeout.is_some_and(|t| t.is_zero()) {
            return Err(FarmError::Invalid("a receive timeout must be longer than zero".into()));
        }
        self.timeout = timeout;
        Ok(())
    }

    fn message(&mut self) -> std::result::Result<Incoming, Fault> {
        let (kind, data) = self.record(true)?;
        if kind != record::HEADER {
            return Err(Fault::Fatal(FarmError::Protocol("a payload record arrived where a header belongs".into())));
        }
        let message = Message::decode(data)?;
        if !message.carries_payload() {
            return Ok(Incoming { message, payload: None });
        }
        let limit = match &message {
            Message::Bundle { size, .. } if *size <= MAX_PAYLOAD => *size,
            Message::Bundle { size, .. } => {
                return Err(Fault::Fatal(FarmError::Protocol(format!("a bundle of {size} bytes is larger than the wire allows"))))
            }
            _ => MAX_PAYLOAD,
        };
        let path = self.part_path()?;
        let mut options = OpenOptions::new();
        options.write(true).create_new(true);
        #[cfg(unix)]
        std::os::unix::fs::OpenOptionsExt::mode(&mut options, 0o600);
        let file = options.open(&path).map_err(FarmError::Io)?;
        match self.payload(file, limit) {
            Ok((len, sha256)) => {
                if matches!(message, Message::Bundle { size, .. } if size != len) {
                    let _ = fs::remove_file(&path);
                    return Err(Fault::Fatal(FarmError::Protocol("a bundle arrived shorter than its stated size".into())));
                }
                Ok(Incoming { message, payload: Some(Arrived { path, len, sha256 }) })
            }
            Err(e) => {
                let _ = fs::remove_file(&path);
                Err(Fault::Fatal(e))
            }
        }
    }

    fn payload(&mut self, mut file: File, limit: u64) -> Result<(u64, [u8; 32])> {
        let mut hash = Sha256::new();
        let mut total = 0u64;
        loop {
            let (kind, data) = self.record(false).map_err(|f| match f {
                Fault::Idle(e) | Fault::Fatal(FarmError::Io(e)) => FarmError::Io(e),
                Fault::Fatal(e) => e,
            })?;
            match kind {
                record::CHUNK if !data.is_empty() => {
                    total += data.len() as u64;
                    if total > limit {
                        return Err(FarmError::Protocol("a payload is longer than the wire or its header allows".into()));
                    }
                    hash.update(data);
                    file.write_all(data)?;
                }
                record::END if data.len() == record::END_DATA => {
                    let mut stated = [0u8; 8];
                    stated.copy_from_slice(&data[..8]);
                    let mut sha256 = [0u8; 32];
                    sha256.copy_from_slice(&data[8..]);
                    if u64::from_be_bytes(stated) != total || sha256[..] != hash.finalize()[..] {
                        return Err(FarmError::Protocol("a payload's length or SHA-256 does not match its end record".into()));
                    }
                    file.flush()?;
                    return Ok((total, sha256));
                }
                _ => return Err(FarmError::Protocol("a payload record is out of place or malformed".into())),
            }
        }
    }

    fn record(&mut self, first: bool) -> std::result::Result<(u8, &[u8]), Fault> {
        let mut prefix = [0u8; 4];
        let mut got = 0;
        self.stream.set_read_timeout(if first { self.timeout } else { Some(STALL) }).map_err(FarmError::Io)?;
        while got < 4 {
            match self.stream.read(&mut prefix[got..]) {
                Ok(0) => return Err(Fault::Fatal(FarmError::Io(ErrorKind::UnexpectedEof.into()))),
                Ok(n) => {
                    if got == 0 && first {
                        self.stream.set_read_timeout(Some(STALL)).map_err(FarmError::Io)?;
                    }
                    got += n;
                }
                Err(e) if e.kind() == ErrorKind::Interrupted => {}
                Err(e) if got == 0 && first && matches!(e.kind(), ErrorKind::WouldBlock | ErrorKind::TimedOut) => {
                    return Err(Fault::Idle(e))
                }
                Err(e) => return Err(Fault::Fatal(FarmError::Io(e))),
            }
        }
        let len = u32::from_be_bytes(prefix) as usize;
        if !(1 + record::TAG..=record::MAX_RECORD).contains(&len) {
            return Err(Fault::Fatal(FarmError::Protocol(format!("a record of {len} bytes breaks the wire's size limit"))));
        }
        self.buf.resize(len, 0);
        self.stream.read_exact(&mut self.buf).map_err(|e| match e.kind() {
            ErrorKind::UnexpectedEof => FarmError::Io(std::io::Error::new(e.kind(), "the connection ended inside a record")),
            _ => FarmError::Io(e),
        })?;
        Ok(self.open.open(prefix, &mut self.buf)?)
    }

    fn part_path(&self) -> Result<PathBuf> {
        let mut tag = [0u8; 8];
        handshake::random(&mut tag)?;
        Ok(self.spool.join(format!("farm-{}.part", tag.iter().map(|b| format!("{b:02x}")).collect::<String>())))
    }
}

fn closed() -> FarmError {
    FarmError::Io(std::io::Error::new(ErrorKind::NotConnected, "the farm connection is closed"))
}

fn resolve(address: &str) -> Result<Vec<SocketAddr>> {
    let address = address.trim();
    let bad = || FarmError::Invalid(format!("{address:?} is not a worker address (host or host:port)"));
    if address.is_empty() {
        return Err(bad());
    }
    let port = crate::DEFAULT_PORT;
    if let Ok(at) = address.parse::<SocketAddr>() {
        return Ok(vec![at]);
    }
    if let Ok(ip) = address.parse::<IpAddr>() {
        return Ok(vec![SocketAddr::new(ip, port)]);
    }
    if let Some(ip) = address.strip_prefix('[').and_then(|a| a.strip_suffix(']')).and_then(|a| a.parse::<IpAddr>().ok()) {
        return Ok(vec![SocketAddr::new(ip, port)]);
    }
    let (host, port) = match address.rsplit_once(':') {
        Some((host, p)) if !host.contains(':') => (host, p.parse::<u16>().map_err(|_| bad())?),
        Some(_) => return Err(bad()),
        None => (address, port),
    };
    if host.is_empty() {
        return Err(bad());
    }
    let found: Vec<SocketAddr> = (host, port).to_socket_addrs().map_err(FarmError::Io)?.collect();
    if found.is_empty() {
        return Err(bad());
    }
    Ok(found)
}
