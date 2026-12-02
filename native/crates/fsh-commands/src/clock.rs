//! The one time source of the engine. Natively it is `std::time::Instant`; on wasm32, where `Instant::now` panics,
//! the host installs a clock with `set_clock` (fsh-wasm passes one backed by the browser), and until then time
//! stands still.

use std::ops::Add;
use std::sync::OnceLock;
use std::time::Duration;

pub use fsh_render_cpu::Clock;

static INSTALLED: OnceLock<Clock> = OnceLock::new();

#[cfg(target_arch = "wasm32")]
fn still() -> f64 {
    0.0
}

/// Installs the clock every timing in this process uses (seconds, monotonic; only differences matter). The first
/// call wins; returns false when a clock was already installed.
pub fn set_clock(clock: Clock) -> bool {
    INSTALLED.set(clock).is_ok()
}

/// The clock in force: the installed one, else the platform's.
pub fn source() -> Clock {
    if let Some(c) = INSTALLED.get() {
        return *c;
    }
    #[cfg(target_arch = "wasm32")]
    {
        still
    }
    #[cfg(not(target_arch = "wasm32"))]
    {
        fsh_render_cpu::default_clock()
    }
}

/// A point in time on the engine clock.
#[derive(Clone, Copy, Debug, PartialEq, PartialOrd)]
pub struct Moment(f64);

impl Moment {
    /// Now.
    pub fn now() -> Self {
        Self(source()())
    }

    /// Time since this moment (zero if the clock went back).
    pub fn elapsed(&self) -> Duration {
        Self::now().saturating_duration_since(*self)
    }

    /// Time from `earlier` to this moment, zero when `earlier` is later.
    pub fn saturating_duration_since(&self, earlier: Moment) -> Duration {
        Duration::try_from_secs_f64((self.0 - earlier.0).max(0.0)).unwrap_or(Duration::ZERO)
    }
}

impl Add<Duration> for Moment {
    type Output = Moment;

    fn add(self, d: Duration) -> Moment {
        Moment(self.0 + d.as_secs_f64())
    }
}
