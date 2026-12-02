use crate::error::{IoError, Result};
use std::sync::atomic::{AtomicBool, AtomicU32, AtomicU8, Ordering};

/// Which step an import is in.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
#[repr(u8)]
pub enum Stage {
    /// Not started.
    Idle = 0,
    /// Parsing the file.
    Reading = 1,
    /// Checking and dropping degenerate triangles.
    Validating = 2,
    /// Welding equal vertices.
    Welding = 3,
    /// Generating normals.
    Normals = 4,
    /// Finding duplicate meshes.
    Instancing = 5,
    /// Units, up axis and placement.
    Placing = 6,
    /// Building the import command.
    Converting = 7,
    /// Finished.
    Done = 8,
    /// Generating tangents.
    Tangents = 9,
}

impl Stage {
    fn from_u8(v: u8) -> Stage {
        match v {
            1 => Stage::Reading,
            2 => Stage::Validating,
            3 => Stage::Welding,
            4 => Stage::Normals,
            5 => Stage::Instancing,
            6 => Stage::Placing,
            7 => Stage::Converting,
            8 => Stage::Done,
            9 => Stage::Tangents,
            _ => Stage::Idle,
        }
    }

    /// Short snake_case name.
    pub fn as_str(self) -> &'static str {
        match self {
            Stage::Idle => "idle",
            Stage::Reading => "reading",
            Stage::Validating => "validating",
            Stage::Welding => "welding",
            Stage::Normals => "normals",
            Stage::Instancing => "instancing",
            Stage::Placing => "placing",
            Stage::Converting => "converting",
            Stage::Done => "done",
            Stage::Tangents => "tangents",
        }
    }
}

/// Progress and cancel shared between an import thread and its caller.
#[derive(Debug, Default)]
pub struct Watch {
    stage: AtomicU8,
    fraction: AtomicU32,
    cancel: AtomicBool,
}

impl Watch {
    /// Fresh watch at stage idle.
    pub fn new() -> Self {
        Self::default()
    }

    /// Records the stage and the fraction done within it (0..1).
    pub fn set(&self, stage: Stage, fraction: f32) {
        self.stage.store(stage as u8, Ordering::Relaxed);
        self.fraction.store(fraction.clamp(0.0, 1.0).to_bits(), Ordering::Relaxed);
    }

    /// Current stage.
    pub fn stage(&self) -> Stage {
        Stage::from_u8(self.stage.load(Ordering::Relaxed))
    }

    /// Fraction done within the current stage.
    pub fn fraction(&self) -> f32 {
        f32::from_bits(self.fraction.load(Ordering::Relaxed))
    }

    /// Asks the running import to stop at its next check.
    pub fn cancel(&self) {
        self.cancel.store(true, Ordering::Relaxed);
    }

    /// True once cancel was asked for.
    pub fn is_cancelled(&self) -> bool {
        self.cancel.load(Ordering::Relaxed)
    }

    /// For long inner loops: every 65536th `i` returns `Cancelled` if the flag is up; progress is left as it is.
    pub fn poll(&self, i: usize) -> Result<()> {
        if i & 0xFFFF == 0 && self.is_cancelled() {
            Err(IoError::Cancelled)
        } else {
            Ok(())
        }
    }

    /// Records progress and returns `Cancelled` if the flag is up.
    pub fn step(&self, stage: Stage, fraction: f32) -> Result<()> {
        self.set(stage, fraction);
        if self.is_cancelled() {
            Err(IoError::Cancelled)
        } else {
            Ok(())
        }
    }
}
