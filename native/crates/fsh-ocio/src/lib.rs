//! OpenColorIO version 2 configurations read and evaluated by FormShot's own code: colour spaces, displays, views, looks and their transforms.

mod error;
pub mod yaml;

pub use error::{OcioError, Result};
