//! OpenColorIO version 2 configurations read and evaluated by FormShot's own code: colour spaces, displays, views, looks and their transforms.

mod aces;
mod build;
mod builtin;
pub mod colorimetry;
mod config;
mod error;
pub mod lut;
pub mod ops;
mod processor;
pub mod transform;
pub mod yaml;

pub use config::{ColourSpace, Config, FileRule, Look, NamedTransform, ReferenceKind, View, ViewTransform, ViewingRule};
pub use error::{OcioError, Result};
pub use processor::Processor;
pub use transform::{Direction, Interpolation, NegativeStyle, Transform};
