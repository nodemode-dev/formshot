//! Farm connections (contract A): the X25519 and HKDF handshake bound to the farm token, then
//! ChaCha20-Poly1305 records per direction with counter nonces. A connection splits into a sender and
//! a receiver so one thread can send while another waits for the peer.

use crate::msg::Message;
use crate::token::Token;
use crate::{FarmError, Result};
use std::net::TcpStream;
use std::path::{Path, PathBuf};
use std::time::Duration;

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
}

impl Connection {
    /// Connects to a worker (`host:port`, port 7740 when absent) and shakes hands as the dispatcher.
    pub fn connect(address: &str, token: &Token, timeout: Duration) -> Result<Connection> {
        let _ = (address, token.bytes(), timeout);
        Err(FarmError::Unsupported("wire::Connection::connect"))
    }

    /// Shakes hands on a stream a worker accepted.
    pub fn accept(stream: TcpStream, token: &Token) -> Result<Connection> {
        let _ = (stream, token);
        Err(FarmError::Unsupported("wire::Connection::accept"))
    }

    /// The peer's address as text.
    pub fn peer(&self) -> String {
        self.stream.peer_addr().map(|a| a.to_string()).unwrap_or_default()
    }

    /// Splits into the two directions. Payloads that arrive go to part files in `spool`.
    pub fn split(self, spool: &Path) -> Result<(Sender, Receiver)> {
        let _ = spool;
        Err(FarmError::Unsupported("wire::Connection::split"))
    }
}

/// The sending direction. Sending after a failure, or past the counter's end, is an error and closes the connection.
pub struct Sender {
    _private: (),
}

impl Sender {
    /// Sends one message; a payload is required exactly when `message.carries_payload()`.
    pub fn send(&mut self, message: &Message, payload: Outgoing<'_>) -> Result<()> {
        let _ = (message, payload);
        Err(FarmError::Unsupported("wire::Sender::send"))
    }

    /// Closes both directions of the socket (the receiver's `recv` then ends with an error).
    pub fn shutdown(&self) {}
}

/// The receiving direction.
pub struct Receiver {
    _private: (),
}

impl Receiver {
    /// Waits for the next message (and its payload). A broken record, tag or counter closes the connection.
    pub fn recv(&mut self) -> Result<Incoming> {
        Err(FarmError::Unsupported("wire::Receiver::recv"))
    }

    /// How long `recv` waits for a record before it fails; None waits for ever.
    pub fn set_timeout(&mut self, timeout: Option<Duration>) -> Result<()> {
        let _ = timeout;
        Err(FarmError::Unsupported("wire::Receiver::set_timeout"))
    }
}
