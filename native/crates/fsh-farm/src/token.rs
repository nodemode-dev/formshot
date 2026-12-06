//! The farm token (contract A): 32 random bytes shared by every machine of one farm, kept hex in
//! `<home>/.formshot/farm/token` (folder 0700, file 0600). It never crosses the wire and is never printed.

use crate::{FarmError, Result};
use sha2::{Digest, Sha256};
use std::fs::{self, File, OpenOptions};
use std::io::{ErrorKind, Read, Write};
use std::path::{Path, PathBuf};
use zeroize::{Zeroize, Zeroizing};

/// The token's bytes, cleared from memory when dropped. `Debug` shows no byte of it.
pub struct Token {
    bytes: [u8; 32],
}

impl std::fmt::Debug for Token {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        f.write_str("Token(..)")
    }
}

/// What may be said about the token without revealing it.
#[derive(Clone, Debug, PartialEq)]
pub struct TokenStatus {
    pub exists: bool,
    pub path: PathBuf,
    /// The first 8 hex digits of SHA-256 over the token, to compare machines; None without a token.
    pub fingerprint: Option<String>,
    /// A sentence when the file or its folder is readable by others, or the file is not a token.
    pub problem: Option<String>,
}

/// `FORMSHOT_HOME`, else the user's home folder.
pub fn home() -> PathBuf {
    let given = |k: &str| std::env::var_os(k).filter(|v| !v.is_empty()).map(PathBuf::from);
    given("FORMSHOT_HOME").or_else(|| given("HOME")).or_else(|| given("USERPROFILE")).unwrap_or_else(|| PathBuf::from("."))
}

/// `<home>/.formshot/farm`.
pub fn folder(home: &Path) -> PathBuf {
    home.join(".formshot").join("farm")
}

/// `<home>/.formshot/farm/token`.
pub fn path(home: &Path) -> PathBuf {
    folder(home).join("token")
}

pub fn status(home: &Path) -> TokenStatus {
    let file = path(home);
    let exists = fs::symlink_metadata(&file).is_ok();
    let (fingerprint, problem) = match Token::load(home) {
        Ok(Some(token)) => (Some(token.fingerprint()), None),
        Ok(None) => (None, None),
        Err(e) => (None, Some(e.to_string())),
    };
    TokenStatus { exists, path: file, fingerprint, problem }
}

impl Token {
    /// The stored token, or None when there is none. Refuses a file readable by others.
    pub fn load(home: &Path) -> Result<Option<Token>> {
        let file = path(home);
        let meta = match fs::symlink_metadata(&file) {
            Ok(m) => m,
            Err(e) if e.kind() == ErrorKind::NotFound => return Ok(None),
            Err(e) => return Err(problem(format!("the farm token file {} cannot be read: {e}", file.display()))),
        };
        if !meta.is_file() {
            return Err(problem(format!("the farm token file {} is not a plain file", file.display())));
        }
        private(&folder(home), true)?;
        private(&file, false)?;
        let text = read_small(&file)?;
        parse(&text).map(Some).ok_or_else(|| problem(format!("{} does not hold a farm token (64 hex digits)", file.display())))
    }

    /// Makes a new random token and stores it; refuses to replace one unless `replace`.
    pub fn create(home: &Path, replace: bool) -> Result<Token> {
        let file = path(home);
        if !replace && fs::symlink_metadata(&file).is_ok() {
            return Err(problem(format!(
                "a farm token already exists in {}; replacing it means importing the new one on every machine of the farm",
                file.display()
            )));
        }
        let mut token = Token { bytes: [0; 32] };
        getrandom::fill(&mut token.bytes).map_err(|e| problem(format!("no randomness for a new farm token: {e}")))?;
        store(home, &token)?;
        Ok(token)
    }

    /// Reads a token file written by `export` on another machine and stores it here.
    pub fn import(home: &Path, from: &Path) -> Result<Token> {
        let meta = fs::metadata(from).map_err(|e| problem(format!("{} cannot be read: {e}", from.display())))?;
        if !meta.is_file() {
            return Err(problem(format!("{} is not a plain file", from.display())));
        }
        let text = read_small(from)?;
        let token = parse(&text).ok_or_else(|| problem(format!("{} does not hold a farm token (64 hex digits)", from.display())))?;
        store(home, &token)?;
        Ok(token)
    }

    /// Writes the stored token to a new file (0600) for another machine to import.
    pub fn export(home: &Path, to: &Path) -> Result<()> {
        let token = Token::load(home)?.ok_or_else(|| {
            problem("there is no farm token on this machine; create one or import one first (farm token create, farm token import)".into())
        })?;
        let mut out = new_private(to).map_err(|e| match e.kind() {
            ErrorKind::AlreadyExists => problem(format!("{} already exists; export the farm token to a new file", to.display())),
            _ => problem(format!("{} cannot be written: {e}", to.display())),
        })?;
        let written = out.write_all(token.hex().as_bytes()).and_then(|_| out.sync_all());
        if let Err(e) = written {
            drop(out);
            let _ = fs::remove_file(to);
            return Err(problem(format!("{} cannot be written: {e}", to.display())));
        }
        Ok(())
    }

    pub fn fingerprint(&self) -> String {
        let digest = Sha256::digest(self.bytes);
        digest[..4].iter().map(|b| format!("{b:02x}")).collect()
    }

    fn hex(&self) -> Zeroizing<String> {
        const DIGITS: &[u8; 16] = b"0123456789abcdef";
        let mut s = Zeroizing::new(String::with_capacity(65));
        for b in self.bytes {
            s.push(DIGITS[(b >> 4) as usize] as char);
            s.push(DIGITS[(b & 15) as usize] as char);
        }
        s.push('\n');
        s
    }

    pub(crate) fn bytes(&self) -> &[u8; 32] {
        &self.bytes
    }
}

impl Drop for Token {
    fn drop(&mut self) {
        self.bytes.zeroize();
    }
}

fn problem(message: String) -> FarmError {
    FarmError::Token(message)
}

fn parse(text: &[u8]) -> Option<Token> {
    let text = text.trim_ascii();
    if text.len() != 64 {
        return None;
    }
    let digit = |c: u8| match c {
        b'0'..=b'9' => Some(c - b'0'),
        b'a'..=b'f' => Some(c - b'a' + 10),
        b'A'..=b'F' => Some(c - b'A' + 10),
        _ => None,
    };
    let mut token = Token { bytes: [0; 32] };
    for (i, pair) in text.as_chunks::<2>().0.iter().enumerate() {
        token.bytes[i] = (digit(pair[0])? << 4) | digit(pair[1])?;
    }
    Some(token)
}

fn read_small(file: &Path) -> Result<Zeroizing<Vec<u8>>> {
    let mut text = Zeroizing::new(Vec::with_capacity(256));
    File::open(file)
        .and_then(|f| f.take(257).read_to_end(&mut text))
        .map_err(|e| problem(format!("{} cannot be read: {e}", file.display())))?;
    if text.len() > 256 {
        return Err(problem(format!("{} does not hold a farm token (64 hex digits)", file.display())));
    }
    Ok(text)
}

#[cfg(unix)]
fn private(p: &Path, is_folder: bool) -> Result<()> {
    use std::os::unix::fs::PermissionsExt;
    let mode = fs::metadata(p).map_err(|e| problem(format!("{} cannot be read: {e}", p.display())))?.permissions().mode();
    if mode & 0o077 != 0 {
        let (what, fix) = if is_folder { ("folder", "700") } else { ("file", "600") };
        return Err(problem(format!(
            "the farm token {what} {} can be read by other users (mode {:o}); run chmod {fix} on it",
            p.display(),
            mode & 0o777
        )));
    }
    Ok(())
}

#[cfg(not(unix))]
fn private(_: &Path, _: bool) -> Result<()> {
    Ok(())
}

fn new_private(p: &Path) -> std::io::Result<File> {
    let mut options = OpenOptions::new();
    options.write(true).create_new(true);
    #[cfg(unix)]
    std::os::unix::fs::OpenOptionsExt::mode(&mut options, 0o600);
    options.open(p)
}

fn make_folder(home: &Path) -> Result<PathBuf> {
    let dir = folder(home);
    let fail = |e: std::io::Error| problem(format!("the farm folder {} cannot be made: {e}", dir.display()));
    if let Some(parent) = dir.parent().filter(|p| !p.is_dir()) {
        let mut outer = fs::DirBuilder::new();
        outer.recursive(true);
        #[cfg(unix)]
        std::os::unix::fs::DirBuilderExt::mode(&mut outer, 0o700);
        outer.create(parent).map_err(fail)?;
    }
    #[cfg_attr(not(unix), allow(unused_mut))]
    let mut builder = fs::DirBuilder::new();
    #[cfg(unix)]
    std::os::unix::fs::DirBuilderExt::mode(&mut builder, 0o700);
    match builder.create(&dir) {
        Ok(()) => {}
        Err(e) if e.kind() == ErrorKind::AlreadyExists && dir.is_dir() => {}
        Err(e) => return Err(fail(e)),
    }
    #[cfg(unix)]
    {
        use std::os::unix::fs::PermissionsExt;
        fs::set_permissions(&dir, fs::Permissions::from_mode(0o700)).map_err(fail)?;
    }
    Ok(dir)
}

fn store(home: &Path, token: &Token) -> Result<()> {
    let dir = make_folder(home)?;
    let target = path(home);
    let mut tag = [0u8; 8];
    getrandom::fill(&mut tag).map_err(|e| problem(format!("no randomness for a temporary file name: {e}")))?;
    let part = dir.join(format!("token.{}.part", tag.iter().map(|b| format!("{b:02x}")).collect::<String>()));
    let fail = |e: std::io::Error| problem(format!("the farm token file {} cannot be written: {e}", target.display()));
    let written = new_private(&part).and_then(|mut f| {
        f.write_all(token.hex().as_bytes())?;
        f.sync_all()
    });
    if let Err(e) = written.and_then(|_| fs::rename(&part, &target)) {
        let _ = fs::remove_file(&part);
        return Err(fail(e));
    }
    Ok(())
}
