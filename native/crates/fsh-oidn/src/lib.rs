//! Intel Open Image Denoise, loaded at run time from a library fetched on demand and checked by its SHA-256.
//! Native only: the library is found on disk (`FORMSHOT_OIDN`, beside the program, then the user cache), loaded on
//! first use and bound by hand; nothing here touches the network.

mod contract;
mod error;
mod ffi;
mod handles;
mod locate;
mod run;
mod status;

pub use contract::{DenoiseInput, DenoiseOptions, Quality};
pub use error::{OidnError, Result};
pub use locate::{cache_dir, installed, locate, oidn_dir, Located, Origin, ENV_LIBRARY, LIBRARY};
pub use run::{denoise, denoise_alpha, last_run, release, set_device_preference, DevicePreference, PhysicalDevice, RunInfo};
pub use status::{status, Status};
