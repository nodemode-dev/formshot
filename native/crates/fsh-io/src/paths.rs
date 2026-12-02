use crate::error::{IoError, Result};
use std::path::{Path, PathBuf};

/// Resolves files a model refers to, only inside the model's own folder.
#[derive(Clone, Debug, Default)]
pub struct Siblings {
    folder: Option<PathBuf>,
}

impl Siblings {
    /// No folder: every sibling reference fails with `MissingSibling`.
    pub fn none() -> Self {
        Self { folder: None }
    }

    /// Siblings of `model`, resolved inside its canonical folder.
    pub fn of(model: &Path) -> Self {
        let folder = model
            .canonicalize()
            .ok()
            .and_then(|p| p.parent().map(Path::to_path_buf));
        Self { folder }
    }

    /// Siblings inside `folder`.
    pub fn in_folder(folder: &Path) -> Self {
        Self { folder: folder.canonicalize().ok() }
    }

    /// Canonical path of a referenced file; refuses URLs and anything outside the folder.
    pub fn resolve(&self, reference: &str) -> Result<PathBuf> {
        let Some(folder) = &self.folder else {
            return Err(IoError::MissingSibling(format!(
                "{reference} (read the model from its path so files beside it can be found)"
            )));
        };
        let decoded = percent_decode(reference.trim());
        if decoded.is_empty() {
            return Err(IoError::MissingSibling("empty file reference".into()));
        }
        if let Some(colon) = decoded.find(':') {
            let scheme = &decoded[..colon];
            if scheme.len() > 1 && scheme.chars().all(|c| c.is_ascii_alphanumeric() || "+-.".contains(c)) {
                return Err(IoError::OutsideFolder(reference.to_string()));
            }
        }
        let rel = decoded.replace('\\', "/");
        let joined = folder.join(&rel);
        let canon = joined
            .canonicalize()
            .map_err(|_| IoError::MissingSibling(reference.to_string()))?;
        if !canon.starts_with(folder) {
            return Err(IoError::OutsideFolder(reference.to_string()));
        }
        if !canon.is_file() {
            return Err(IoError::MissingSibling(reference.to_string()));
        }
        Ok(canon)
    }

    /// Reads a referenced file.
    pub fn read(&self, reference: &str) -> Result<Vec<u8>> {
        let p = self.resolve(reference)?;
        std::fs::read(&p).map_err(|e| IoError::MissingSibling(format!("{reference}: {e}")))
    }
}

fn percent_decode(s: &str) -> String {
    let b = s.as_bytes();
    let mut out = Vec::with_capacity(b.len());
    let mut i = 0;
    while i < b.len() {
        if b[i] == b'%' && i + 2 < b.len() {
            let hex = |c: u8| (c as char).to_digit(16);
            if let (Some(h), Some(l)) = (hex(b[i + 1]), hex(b[i + 2])) {
                out.push((h * 16 + l) as u8);
                i += 3;
                continue;
            }
        }
        out.push(b[i]);
        i += 1;
    }
    String::from_utf8_lossy(&out).into_owned()
}

/// File stem of a path, or "Model".
pub fn stem(path: &Path) -> String {
    path.file_stem()
        .and_then(|s| s.to_str())
        .filter(|s| !s.is_empty())
        .unwrap_or("Model")
        .to_string()
}
