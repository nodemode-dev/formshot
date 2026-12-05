use crate::msg::Format;
use crate::wire::Arrived;
use crate::{FarmError, Result};
use std::fs;
use std::io::{Read, Write};
use std::path::{Path, PathBuf};

/// The final path of a job's picture.
pub(super) fn target(folder: &Path, name: &str, format: Format) -> PathBuf {
    folder.join(format!("{name}.{}", format.extension()))
}

fn part_of(folder: &Path, name: &str, format: Format, job: u64) -> PathBuf {
    folder.join(format!(".{name}.{}.{job}.part", format.extension()))
}

fn looks_like(format: Format, head: &[u8]) -> bool {
    match format {
        Format::Png => head.starts_with(b"\x89PNG\r\n\x1a\n"),
        Format::Jpeg => head.starts_with(&[0xff, 0xd8, 0xff]),
        Format::Exr => head.starts_with(&[0x76, 0x2f, 0x31, 0x01]),
    }
}

/// Moves an arrived picture to `<folder>/<name>.<ext>` through a part file beside it, so the final name only ever
/// holds a whole picture: the payload is checked to be the asked format, renamed (or copied when the spool is on
/// another file system) to the part file, flushed, then renamed over the final name. Every failure removes the part
/// file and the payload.
pub(super) fn place(arrived: &Arrived, folder: &Path, name: &str, format: Format, job: u64) -> Result<PathBuf> {
    let part = part_of(folder, name, format, job);
    let result = (|| -> Result<PathBuf> {
        let mut head = [0u8; 8];
        let n = fs::File::open(&arrived.path)?.read(&mut head)?;
        if arrived.len == 0 || !looks_like(format, &head[..n]) {
            return Err(FarmError::Protocol(format!("the picture that came back is not a {} file", format.as_str())));
        }
        fs::create_dir_all(folder)?;
        if fs::rename(&arrived.path, &part).is_err() {
            let mut from = fs::File::open(&arrived.path)?;
            let mut to = fs::File::create(&part)?;
            std::io::copy(&mut from, &mut to)?;
            to.flush()?;
        }
        let f = fs::OpenOptions::new().read(true).open(&part)?;
        if f.metadata()?.len() != arrived.len {
            return Err(FarmError::Protocol("the picture changed size while it was written".into()));
        }
        f.sync_all()?;
        #[cfg(unix)]
        {
            use std::os::unix::fs::PermissionsExt;
            fs::set_permissions(&part, fs::Permissions::from_mode(0o644))?;
        }
        let done = target(folder, name, format);
        fs::rename(&part, &done)?;
        Ok(done)
    })();
    let _ = fs::remove_file(&arrived.path);
    if result.is_err() {
        let _ = fs::remove_file(&part);
    }
    result
}

/// Removes a payload that is not wanted (a cancelled or reassigned job).
pub(super) fn discard(arrived: &Arrived) {
    let _ = fs::remove_file(&arrived.path);
}
