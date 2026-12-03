use crate::error::{IoError, Result};
use crate::picture::{Picture, Samples};
use zune_jpeg::zune_core::bytestream::ZCursor;
use zune_jpeg::zune_core::colorspace::ColorSpace;
use zune_jpeg::zune_core::options::DecoderOptions;
use zune_jpeg::JpegDecoder;

/// Largest width or height accepted.
pub const JPEG_MAX_SIDE: usize = 16384;

/// True when the bytes start like a JPEG file (SOI then a marker).
pub fn is_jpeg(bytes: &[u8]) -> bool {
    bytes.len() >= 3 && bytes[0] == 0xff && bytes[1] == 0xd8 && bytes[2] == 0xff
}

/// Decodes a baseline or progressive JPEG (greyscale, YCbCr, RGB, CMYK or YCCK) into an 8-bit picture with 1
/// (grey) or 3 (RGB) channels, top row first; the EXIF orientation is ignored.
pub fn read_jpeg(bytes: &[u8]) -> Result<Picture> {
    if !is_jpeg(bytes) {
        return Err(IoError::Malformed("not a JPEG file".into()));
    }
    let options = DecoderOptions::default().set_max_width(JPEG_MAX_SIDE).set_max_height(JPEG_MAX_SIDE).set_strict_mode(false);
    let mut probe = JpegDecoder::new_with_options(ZCursor::new(bytes), options);
    probe.decode_headers().map_err(|e| IoError::Malformed(format!("JPEG header: {e:?}")))?;
    let grey = matches!(probe.input_colorspace(), Some(ColorSpace::Luma));
    let out = if grey { ColorSpace::Luma } else { ColorSpace::RGB };
    let mut decoder = JpegDecoder::new_with_options(ZCursor::new(bytes), options.jpeg_set_out_colorspace(out));
    let data = decoder.decode().map_err(|e| IoError::Malformed(format!("JPEG data: {e:?}")))?;
    let info = decoder.info().ok_or_else(|| IoError::Malformed("JPEG without a frame header".into()))?;
    let (w, h) = (info.width as u32, info.height as u32);
    let px = w as usize * h as usize;
    if px == 0 {
        return Err(IoError::Malformed("JPEG of zero size".into()));
    }
    let channels = data.len() / px;
    match channels {
        1 | 3 if data.len() == px * channels => Picture::new(w, h, channels as u8, Samples::U8(data)),
        4 if data.len() == px * 4 => {
            let rgb = data.as_chunks::<4>().0.iter().flat_map(|c| [c[0], c[1], c[2]]).collect();
            Picture::new(w, h, 3, Samples::U8(rgb))
        }
        _ => Err(IoError::Malformed(format!("JPEG decoded to {} bytes for {w}x{h}", data.len()))),
    }
}
