//! The farm token (contract A): 32 random bytes shared by every machine of one farm, kept hex in
//! `<home>/.formshot/farm/token` (folder 0700, file 0600). It never crosses the wire and is never printed.

use crate::{FarmError, Result};
use std::path::{Path, PathBuf};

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
    TokenStatus { exists: false, path: path(home), fingerprint: None, problem: Some("token::status is not built yet".into()) }
}

impl Token {
    /// The stored token, or None when there is none. Refuses a file readable by others.
    pub fn load(home: &Path) -> Result<Option<Token>> {
        let _ = home;
        Err(FarmError::Unsupported("Token::load"))
    }

    /// Makes a new random token and stores it; refuses to replace one unless `replace`.
    pub fn create(home: &Path, replace: bool) -> Result<Token> {
        let _ = (home, replace);
        Err(FarmError::Unsupported("Token::create"))
    }

    /// Reads a token file written by `export` on another machine and stores it here.
    pub fn import(home: &Path, from: &Path) -> Result<Token> {
        let _ = (home, from);
        Err(FarmError::Unsupported("Token::import"))
    }

    /// Writes the stored token to a new file (0600) for another machine to import.
    pub fn export(home: &Path, to: &Path) -> Result<()> {
        let _ = (home, to);
        Err(FarmError::Unsupported("Token::export"))
    }

    pub fn fingerprint(&self) -> String {
        String::new()
    }

    pub(crate) fn bytes(&self) -> &[u8; 32] {
        &self.bytes
    }
}
