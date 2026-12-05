use super::{Role, MAGIC};
use crate::token::Token;
use crate::{FarmError, Result};
use hkdf::Hkdf;
use hmac::{Hmac, KeyInit, Mac};
use sha2::Sha256;
use std::io::{ErrorKind, Read, Write};
use std::net::TcpStream;
use x25519_dalek::{x25519, X25519_BASEPOINT_BYTES};
use zeroize::Zeroizing;

const HELLO: usize = 8 + 1 + 32 + 32;
const CONFIRM: usize = 32;
const INFO: &[u8] = b"formshot farm 1";

pub(super) struct Keys {
    pub send: Zeroizing<[u8; 32]>,
    pub recv: Zeroizing<[u8; 32]>,
}

pub(super) fn shake(stream: &mut TcpStream, role: Role, token: &Token) -> Result<Keys> {
    let mut secret = Zeroizing::new([0u8; 32]);
    let mut nonce = [0u8; 32];
    random(&mut secret[..])?;
    random(&mut nonce)?;
    let public = x25519(*secret, X25519_BASEPOINT_BYTES);
    let mut own = [0u8; HELLO];
    own[..8].copy_from_slice(MAGIC);
    own[8] = role.byte();
    own[9..41].copy_from_slice(&nonce);
    own[41..].copy_from_slice(&public);

    let mut peer = [0u8; HELLO];
    if role == Role::Dispatcher {
        put(stream, &own)?;
        take(stream, &mut peer)?;
        check(&peer, &own, role)?;
    } else {
        take(stream, &mut peer)?;
        check(&peer, &own, role)?;
        put(stream, &own)?;
    }

    let mut peer_public = [0u8; 32];
    peer_public.copy_from_slice(&peer[41..]);
    let dh = Zeroizing::new(x25519(*secret, peer_public));
    if dh.iter().all(|&b| b == 0) {
        return Err(FarmError::Handshake("the peer sent a key that gives no shared secret".into()));
    }
    let (hello_d, hello_w) = if role == Role::Dispatcher { (&own, &peer) } else { (&peer, &own) };

    let mut ikm = Zeroizing::new([0u8; 64]);
    ikm[..32].copy_from_slice(&dh[..]);
    ikm[32..].copy_from_slice(token.bytes());
    let mut salt = [0u8; 64];
    salt[..32].copy_from_slice(&hello_d[9..41]);
    salt[32..].copy_from_slice(&hello_w[9..41]);
    let mut info = Vec::with_capacity(INFO.len() + 64);
    info.extend_from_slice(INFO);
    info.extend_from_slice(&hello_d[41..]);
    info.extend_from_slice(&hello_w[41..]);
    let mut okm = Zeroizing::new([0u8; 96]);
    Hkdf::<Sha256>::new(Some(&salt), &ikm[..])
        .expand(&info, &mut okm[..])
        .map_err(|_| FarmError::Handshake("the connection keys could not be derived".into()))?;
    let confirm_key = &okm[64..96];

    if role == Role::Dispatcher {
        let confirm_d = mac(confirm_key, b'D', &[hello_d, hello_w]).finalize().into_bytes();
        put(stream, &confirm_d)?;
        let mut got = [0u8; CONFIRM];
        take(stream, &mut got)?;
        mac(confirm_key, b'W', &[hello_d, hello_w, &confirm_d])
            .verify_slice(&got)
            .map_err(|_| FarmError::Handshake("the worker did not prove that it holds this farm's token".into()))?;
    } else {
        let mut got = [0u8; CONFIRM];
        take(stream, &mut got)?;
        mac(confirm_key, b'D', &[hello_d, hello_w])
            .verify_slice(&got)
            .map_err(|_| FarmError::Handshake("the dispatcher did not prove that it holds this farm's token".into()))?;
        let confirm_w = mac(confirm_key, b'W', &[hello_d, hello_w, &got]).finalize().into_bytes();
        put(stream, &confirm_w)?;
    }

    let key = |range: std::ops::Range<usize>| {
        let mut k = Zeroizing::new([0u8; 32]);
        k.copy_from_slice(&okm[range]);
        k
    };
    let (dw, wd) = (key(0..32), key(32..64));
    Ok(match role {
        Role::Dispatcher => Keys { send: dw, recv: wd },
        Role::Worker => Keys { send: wd, recv: dw },
    })
}

fn mac(key: &[u8], role: u8, parts: &[&[u8]]) -> Hmac<Sha256> {
    let mut m = <Hmac<Sha256> as KeyInit>::new_from_slice(key).expect("HMAC takes a key of any length");
    m.update(&[role]);
    for p in parts {
        m.update(p);
    }
    m
}

fn check(peer: &[u8; HELLO], own: &[u8; HELLO], role: Role) -> Result<()> {
    if &peer[..8] != MAGIC {
        return Err(FarmError::Handshake("the peer is not a FormShot farm end".into()));
    }
    let expected = match role {
        Role::Dispatcher => Role::Worker,
        Role::Worker => Role::Dispatcher,
    };
    if peer[8] != expected.byte() {
        return Err(FarmError::Handshake("the peer answered in the wrong role (a reflected handshake, or two ends of one kind)".into()));
    }
    if peer[9..41] == own[9..41] || peer[41..] == own[41..] {
        return Err(FarmError::Handshake("the peer sent back this end's own handshake".into()));
    }
    Ok(())
}

pub(super) fn random(out: &mut [u8]) -> Result<()> {
    getrandom::fill(out).map_err(|e| FarmError::Handshake(format!("no randomness for the handshake: {e}")))
}

fn put(stream: &mut TcpStream, bytes: &[u8]) -> Result<()> {
    stream.write_all(bytes).map_err(lost)
}

fn take(stream: &mut TcpStream, bytes: &mut [u8]) -> Result<()> {
    stream.read_exact(bytes).map_err(lost)
}

fn lost(e: std::io::Error) -> FarmError {
    match e.kind() {
        ErrorKind::UnexpectedEof | ErrorKind::ConnectionReset | ErrorKind::ConnectionAborted | ErrorKind::BrokenPipe => FarmError::Handshake(
            "the peer closed the connection during the handshake (a different farm token, or not a FormShot farm end)".into(),
        ),
        ErrorKind::WouldBlock | ErrorKind::TimedOut => {
            FarmError::Handshake(format!("the peer did not finish the handshake within {} seconds", super::HANDSHAKE_TIMEOUT.as_secs()))
        }
        _ => FarmError::Io(e),
    }
}
