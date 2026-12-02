use crate::error::{IoError, Result};

/// Integer samples of a picture, row-major, channels interleaved.
#[derive(Clone, Debug, PartialEq)]
pub enum Samples {
    /// 8 bits per sample.
    U8(Vec<u8>),
    /// 16 bits per sample.
    U16(Vec<u16>),
}

impl Samples {
    /// Number of samples.
    pub fn len(&self) -> usize {
        match self {
            Samples::U8(v) => v.len(),
            Samples::U16(v) => v.len(),
        }
    }

    /// True when there are no samples.
    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }
}

/// An integer picture: 1 grey, 2 grey and alpha, 3 RGB or 4 RGBA channels.
#[derive(Clone, Debug, PartialEq)]
pub struct Picture {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Channels per pixel, 1..4.
    pub channels: u8,
    /// Samples, top row first.
    pub samples: Samples,
}

impl Picture {
    /// Checks the size and builds the picture.
    pub fn new(width: u32, height: u32, channels: u8, samples: Samples) -> Result<Self> {
        let p = Self { width, height, channels, samples };
        p.check()?;
        Ok(p)
    }

    /// 8-bit RGBA picture.
    pub fn rgba8(width: u32, height: u32, data: Vec<u8>) -> Result<Self> {
        Self::new(width, height, 4, Samples::U8(data))
    }

    /// 16-bit RGB picture.
    pub fn rgb16(width: u32, height: u32, data: Vec<u16>) -> Result<Self> {
        Self::new(width, height, 3, Samples::U16(data))
    }

    /// Checks channel count and sample count.
    pub fn check(&self) -> Result<()> {
        if !(1..=4).contains(&self.channels) {
            return Err(IoError::InvalidData(format!("{} channels (1 to 4 allowed)", self.channels)));
        }
        let need = self.width as u64 * self.height as u64 * self.channels as u64;
        if self.samples.len() as u64 != need {
            return Err(IoError::InvalidData(format!(
                "{}x{}x{} needs {need} samples, got {}",
                self.width,
                self.height,
                self.channels,
                self.samples.len()
            )));
        }
        Ok(())
    }
}

/// A floating-point picture (scene-linear), 3 (RGB) or 4 (RGBA) channels.
#[derive(Clone, Debug, PartialEq)]
pub struct FloatPicture {
    /// Width in pixels.
    pub width: u32,
    /// Height in pixels.
    pub height: u32,
    /// Channels per pixel, 3 or 4.
    pub channels: u8,
    /// Values, top row first.
    pub data: Vec<f32>,
}

impl FloatPicture {
    /// Checks the size and builds the picture.
    pub fn new(width: u32, height: u32, channels: u8, data: Vec<f32>) -> Result<Self> {
        let p = Self { width, height, channels, data };
        p.check()?;
        Ok(p)
    }

    /// Checks channel count and value count.
    pub fn check(&self) -> Result<()> {
        if !(3..=4).contains(&self.channels) {
            return Err(IoError::InvalidData(format!("{} channels (3 or 4 allowed)", self.channels)));
        }
        let need = self.width as u64 * self.height as u64 * self.channels as u64;
        if self.data.len() as u64 != need {
            return Err(IoError::InvalidData(format!("{}x{} needs {need} values, got {}", self.width, self.height, self.data.len())));
        }
        Ok(())
    }

    /// RGB of pixel (x, y).
    pub fn rgb(&self, x: u32, y: u32) -> [f32; 3] {
        let i = (y as usize * self.width as usize + x as usize) * self.channels as usize;
        match self.data.get(i..i + 3) {
            Some(s) => [s[0], s[1], s[2]],
            None => [0.0; 3],
        }
    }
}
