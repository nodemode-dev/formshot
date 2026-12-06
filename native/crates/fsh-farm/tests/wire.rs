use fsh_farm::msg::Message;
use fsh_farm::token::Token;
use fsh_farm::wire::{Connection, Outgoing, Receiver, Sender};
use std::io::{Read, Write};
use std::net::{Shutdown, TcpListener, TcpStream};
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, Instant};

static NEXT: AtomicU64 = AtomicU64::new(0);

fn scratch(what: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("fsh-farm-wire-{}-{}-{}", std::process::id(), what, NEXT.fetch_add(1, Ordering::SeqCst)));
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn token(what: &str) -> Token {
    Token::create(&scratch(what), false).unwrap()
}

fn same_token_twice() -> (Token, Token) {
    let home = scratch("shared");
    Token::create(&home, false).unwrap();
    (Token::load(&home).unwrap().unwrap(), Token::load(&home).unwrap().unwrap())
}

fn hello(name: &str) -> Message {
    Message::Hello { name: name.into(), version: "0.0.0".into(), protocol: fsh_farm::PROTOCOL, cores: 4, slots: 1, devices: vec!["cpu".into()], busy: 0 }
}

/// A worker that accepts one connection with `token` and hands back the outcome of the handshake.
fn worker(token: Token) -> (String, thread::JoinHandle<fsh_farm::Result<Connection>>) {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let address = listener.local_addr().unwrap().to_string();
    let handle = thread::spawn(move || {
        let (stream, _) = listener.accept().unwrap();
        Connection::accept(stream, &token)
    });
    (address, handle)
}

fn halves(conn: Connection, what: &str) -> (Sender, Receiver) {
    conn.split(&scratch(what)).unwrap()
}

#[test]
fn the_same_token_connects_and_messages_arrive_intact_both_ways() {
    let (a, b) = same_token_twice();
    let (address, accepted) = worker(b);
    let dispatcher = Connection::connect(&address, &a, Duration::from_secs(5)).unwrap();
    let worker = accepted.join().unwrap().unwrap();
    let (mut d_send, mut d_recv) = halves(dispatcher, "d");
    let (mut w_send, mut w_recv) = halves(worker, "w");

    d_send.send(&hello("dispatcher"), Outgoing::None).unwrap();
    let got = w_recv.recv().unwrap();
    assert_eq!(got.message, hello("dispatcher"));
    assert!(got.payload.is_none());

    let picture: Vec<u8> = (0..300_000u32).map(|i| (i.wrapping_mul(2654435761) >> 13) as u8).collect();
    let result = Message::Result { job: 7, format: fsh_farm::msg::Format::Png, width: 10, height: 10, seconds: 0.5 };
    w_send.send(&result, Outgoing::Bytes(&picture)).unwrap();
    let back = d_recv.recv().unwrap();
    assert_eq!(back.message, result);
    let arrived = back.payload.expect("a result carries its picture");
    assert_eq!(arrived.len, picture.len() as u64);
    assert_eq!(std::fs::read(&arrived.path).unwrap(), picture);
}

#[test]
fn a_dispatcher_with_another_token_is_refused_by_the_worker() {
    let (address, accepted) = worker(token("worker"));
    let outcome = Connection::connect(&address, &token("intruder"), Duration::from_secs(5));
    let refused = accepted.join().unwrap();
    assert!(refused.is_err(), "the worker accepted a dispatcher that does not hold its token");
    if let Ok(conn) = outcome {
        let (mut send, _recv) = halves(conn, "intruder");
        let _ = send.send(&hello("intruder"), Outgoing::None);
    }
}

#[test]
fn bytes_that_are_not_a_handshake_are_refused_within_the_timeout() {
    let (address, accepted) = worker(token("worker"));
    let mut raw = TcpStream::connect(&address).unwrap();
    raw.write_all(b"GET / HTTP/1.1\r\nHost: x\r\n\r\n").unwrap();
    let began = Instant::now();
    assert!(accepted.join().unwrap().is_err());
    assert!(began.elapsed() <= fsh_farm::wire::HANDSHAKE_TIMEOUT + Duration::from_secs(2));
}

#[test]
fn a_silent_peer_does_not_hold_a_worker_past_the_handshake_timeout() {
    let (address, accepted) = worker(token("worker"));
    let _raw = TcpStream::connect(&address).unwrap();
    let began = Instant::now();
    assert!(accepted.join().unwrap().is_err());
    assert!(began.elapsed() <= fsh_farm::wire::HANDSHAKE_TIMEOUT + Duration::from_secs(2));
}

/// Forwards bytes between a dispatcher and a worker. Once `armed` is set it flips one bit of the next
/// bytes from the dispatcher, or with `replay` sends them twice.
struct Middle {
    address: String,
    armed: Arc<AtomicBool>,
}

fn middle(target: String, replay: bool) -> Middle {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let address = listener.local_addr().unwrap().to_string();
    let armed = Arc::new(AtomicBool::new(false));
    let flag = armed.clone();
    thread::spawn(move || {
        let (client, _) = listener.accept().unwrap();
        let server = TcpStream::connect(&target).unwrap();
        let (mut c_read, mut s_write) = (client.try_clone().unwrap(), server.try_clone().unwrap());
        let (mut s_read, mut c_write) = (server, client);
        thread::spawn(move || {
            let mut buf = [0u8; 65536];
            while let Ok(n) = s_read.read(&mut buf) {
                if n == 0 || c_write.write_all(&buf[..n]).is_err() {
                    break;
                }
            }
            let _ = c_write.shutdown(Shutdown::Both);
        });
        let held = Mutex::new(Vec::new());
        let mut buf = [0u8; 65536];
        while let Ok(n) = c_read.read(&mut buf) {
            if n == 0 {
                break;
            }
            let chunk = &mut buf[..n];
            if flag.load(Ordering::SeqCst) {
                if replay {
                    held.lock().unwrap().extend_from_slice(chunk);
                } else {
                    chunk[chunk.len() / 2] ^= 0x01;
                    flag.store(false, Ordering::SeqCst);
                }
            }
            if s_write.write_all(chunk).is_err() {
                break;
            }
            if replay && flag.load(Ordering::SeqCst) {
                thread::sleep(Duration::from_millis(200));
                let again = std::mem::take(&mut *held.lock().unwrap());
                flag.store(false, Ordering::SeqCst);
                if s_write.write_all(&again).is_err() {
                    break;
                }
            }
        }
        let _ = s_write.shutdown(Shutdown::Both);
    });
    Middle { address, armed }
}

#[test]
fn a_record_changed_in_transit_is_refused() {
    let (a, b) = same_token_twice();
    let (target, accepted) = worker(b);
    let mitm = middle(target, false);
    let dispatcher = Connection::connect(&mitm.address, &a, Duration::from_secs(5)).unwrap();
    let worker = accepted.join().unwrap().unwrap();
    let (mut send, _d_recv) = halves(dispatcher, "d");
    let (_w_send, mut recv) = halves(worker, "w");
    mitm.armed.store(true, Ordering::SeqCst);
    send.send(&hello("dispatcher"), Outgoing::None).unwrap();
    let error = format!("{:?}", recv.recv().expect_err("a record with a flipped bit was accepted"));
    assert!(error.contains("authentication"), "refused for another reason: {error}");
}

#[test]
fn a_record_sent_twice_is_refused_the_second_time() {
    let (a, b) = same_token_twice();
    let (target, accepted) = worker(b);
    let mitm = middle(target, true);
    let dispatcher = Connection::connect(&mitm.address, &a, Duration::from_secs(5)).unwrap();
    let worker = accepted.join().unwrap().unwrap();
    let (mut send, _d_recv) = halves(dispatcher, "d");
    let (_w_send, mut recv) = halves(worker, "w");
    mitm.armed.store(true, Ordering::SeqCst);
    send.send(&Message::Cancel { job: 3 }, Outgoing::None).unwrap();
    assert_eq!(recv.recv().unwrap().message, Message::Cancel { job: 3 });
    recv.set_timeout(Some(Duration::from_secs(5))).unwrap();
    let began = Instant::now();
    let replayed = recv.recv();
    let error = format!("{:?}", replayed.expect_err("a replayed record was accepted as a second message"));
    assert!(error.contains("authentication"), "refused for another reason: {error}");
    assert!(began.elapsed() < Duration::from_secs(4), "the replay was never delivered, so this proves nothing");
}

#[test]
fn a_token_file_readable_by_others_is_refused() {
    let home = scratch("loose");
    Token::create(&home, false).unwrap();
    assert!(Token::create(&home, false).is_err(), "an existing token was replaced without replace");
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        let file = fsh_farm::token::path(&home);
        std::fs::set_permissions(&file, std::fs::Permissions::from_mode(0o644)).unwrap();
        assert!(Token::load(&home).is_err(), "a world-readable token file was loaded");
    }
}

#[test]
fn the_token_never_shows_in_debug_output_or_its_fingerprint() {
    let home = scratch("quiet");
    let token = Token::create(&home, false).unwrap();
    let stored = std::fs::read_to_string(fsh_farm::token::path(&home)).unwrap();
    let hex: String = stored.chars().filter(|c| c.is_ascii_hexdigit()).collect();
    assert!(hex.len() >= 64);
    let secret = &hex[hex.len() - 64..];
    assert!(!format!("{token:?}").contains(secret));
    assert!(!token.fingerprint().contains(&secret[..16]));
}
