//! OpenColorIO version 2 configurations read and evaluated by FormShot's own code: colour spaces, displays, views, looks and their transforms.

mod error;
pub mod lut;
pub mod transform;
pub mod yaml;

pub use error::{OcioError, Result};
pub use transform::{Direction, Interpolation, NegativeStyle, Transform};
