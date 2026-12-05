use super::MAX_CHUNK;
use crate::{FarmError, Result};
use chacha20poly1305::aead::AeadInOut;
use chacha20poly1305::{ChaCha20Poly1305, Key, KeyInit, Nonce, Tag};

pub(super) const HEADER: u8 = 0;
pub(super) const CHUNK: u8 = 1;
pub(super) const END: u8 = 2;
pub(super) const TAG: usize = 16;
pub(super) const END_DATA: usize = 8 + 32;
pub(super) const MAX_RECORD: usize = 1 + MAX_CHUNK + TAG;

pub(super) struct Direction {
    aead: ChaCha20Poly1305,
    counter: u64,
}

impl Direction {
    pub fn new(key: &[u8; 32]) -> Direction {
        let key: &Key = key.into();
        Direction { aead: ChaCha20Poly1305::new(key), counter: 0 }
    }

    fn next(&mut self) -> Result<Nonce> {
        if self.counter == u64::MAX {
            return Err(FarmError::Protocol("the connection used up its record counter".into()));
        }
        let mut nonce = [0u8; 12];
        nonce[4..].copy_from_slice(&self.counter.to_be_bytes());
        self.counter += 1;
        Ok(Nonce::from(nonce))
    }

    pub fn seal(&mut self, kind: u8, data: &[u8], out: &mut Vec<u8>) -> Result<()> {
        let len = 1 + data.len() + TAG;
        if len > MAX_RECORD {
            return Err(FarmError::Invalid("a record is larger than the wire allows".into()));
        }
        let prefix = (len as u32).to_be_bytes();
        out.clear();
        out.extend_from_slice(&prefix);
        out.push(kind);
        out.extend_from_slice(data);
        let nonce = self.next()?;
        let tag = self
            .aead
            .encrypt_inout_detached(&nonce, &prefix, (&mut out[4..]).into())
            .map_err(|_| FarmError::Protocol("a record could not be sealed".into()))?;
        out.extend_from_slice(&tag);
        Ok(())
    }

    pub fn open<'a>(&mut self, prefix: [u8; 4], body: &'a mut [u8]) -> Result<(u8, &'a [u8])> {
        if body.len() < 1 + TAG {
            return Err(FarmError::Protocol("a record is too short".into()));
        }
        let (text, tag) = body.split_at_mut(body.len() - TAG);
        let tag = Tag::try_from(&*tag).map_err(|_| FarmError::Protocol("a record is too short".into()))?;
        let nonce = self.next()?;
        self.aead
            .decrypt_inout_detached(&nonce, &prefix, (&mut *text).into(), &tag)
            .map_err(|_| FarmError::Protocol("a record failed its authentication (altered, replayed, reordered or from another connection)".into()))?;
        Ok((text[0], &text[1..]))
    }
}

impl Drop for Direction {
    fn drop(&mut self) {
        self.aead = ChaCha20Poly1305::new(&Key::default());
        std::hint::black_box(&self.aead);
    }
}
