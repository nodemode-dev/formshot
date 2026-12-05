use crate::error::{malformed, Result};

const MAX_CHUNK: usize = 0x7E00_0000;

fn literal_block(input: &[u8], out: &mut Vec<u8>) {
    let n = input.len();
    if n < 15 {
        out.push((n as u8) << 4);
    } else {
        out.push(0xF0);
        let mut rest = n - 15;
        while rest >= 255 {
            out.push(255);
            rest -= 255;
        }
        out.push(rest as u8);
    }
    out.extend_from_slice(input);
}

fn block_decode(input: &[u8], out: &mut Vec<u8>, max: usize) -> Result<()> {
    let start = out.len();
    let mut i = 0usize;
    let length = |i: &mut usize, mut n: usize| -> Result<usize> {
        loop {
            let Some(&b) = input.get(*i) else { return malformed("an LZ4 block ends inside a length") };
            *i += 1;
            n += b as usize;
            if b != 255 {
                return Ok(n);
            }
        }
    };
    loop {
        let Some(&token) = input.get(i) else { return malformed("an LZ4 block is empty or cut short") };
        i += 1;
        let mut lit = (token >> 4) as usize;
        if lit == 15 {
            lit = length(&mut i, lit)?;
        }
        let Some(src) = input.get(i..i.saturating_add(lit)) else { return malformed("LZ4 literals run past the block") };
        if out.len() - start + lit > max {
            return malformed("an LZ4 block decodes to more bytes than its frame allows");
        }
        out.extend_from_slice(src);
        i += lit;
        if i == input.len() {
            return Ok(());
        }
        let Some(off) = input.get(i..i + 2) else { return malformed("an LZ4 match offset is cut short") };
        let off = u16::from_le_bytes([off[0], off[1]]) as usize;
        i += 2;
        let mut len = (token & 15) as usize;
        if len == 15 {
            len = length(&mut i, len)?;
        }
        len += 4;
        let have = out.len() - start;
        if off == 0 || off > have {
            return malformed("an LZ4 match points before the start of its block");
        }
        if have + len > max {
            return malformed("an LZ4 block decodes to more bytes than its frame allows");
        }
        let from = out.len() - off;
        if off >= len {
            out.extend_from_within(from..from + len);
        } else {
            out.reserve(len);
            for k in 0..len {
                let b = out[from + k];
                out.push(b);
            }
        }
    }
}

/// Compresses in the framing USD's crate files use around LZ4 (a chunk count byte, then one block, or several
/// blocks each after its i32 size); every block holds literals only.
pub(super) fn compress(input: &[u8]) -> Vec<u8> {
    let mut out = Vec::with_capacity(input.len() + input.len() / 255 + 16);
    if input.len() <= MAX_CHUNK {
        out.push(0);
        literal_block(input, &mut out);
        return out;
    }
    let chunks = input.chunks(MAX_CHUNK);
    out.push(chunks.len() as u8);
    for chunk in chunks {
        let at = out.len();
        out.extend_from_slice(&[0; 4]);
        literal_block(chunk, &mut out);
        let n = (out.len() - at - 4) as i32;
        out[at..at + 4].copy_from_slice(&n.to_le_bytes());
    }
    out
}

/// Decompresses the framing [`compress`] writes, with real LZ4 matches; `max` bounds the output.
pub(super) fn decompress(input: &[u8], max: usize) -> Result<Vec<u8>> {
    let Some((&chunks, mut rest)) = input.split_first() else { return malformed("a compressed block is empty") };
    let mut out = Vec::with_capacity(max.min(input.len().saturating_mul(4).max(64)));
    if chunks == 0 {
        block_decode(rest, &mut out, max)?;
        return Ok(out);
    }
    for _ in 0..chunks {
        let Some(head) = rest.get(..4) else { return malformed("a compressed chunk header is cut short") };
        let n = i32::from_le_bytes([head[0], head[1], head[2], head[3]]);
        let Some(block) = usize::try_from(n).ok().and_then(|n| rest.get(4..4 + n)) else {
            return malformed("a compressed chunk runs past its section");
        };
        let room = max - out.len();
        block_decode(block, &mut out, room.min(MAX_CHUNK))?;
        rest = &rest[4 + block.len()..];
    }
    Ok(out)
}
