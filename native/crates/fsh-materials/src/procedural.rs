mod cells;
mod common;
mod noise;
mod patterns;

/// Procedural pattern kinds; the numbers are the `Op::Proc` flags.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
#[repr(u8)]
pub enum ProcKind {
    /// Gradient noise.
    Noise = 0,
    /// Fractal sum of noise octaves.
    Fbm = 1,
    /// Cellular (Worley) pattern.
    Voronoi = 2,
    /// Three-dimensional checker.
    Checker = 3,
    /// Gradient along an axis or radius.
    Gradient = 4,
    /// Bands or rings.
    Wave = 5,
    /// Brushed-metal streaks (a height).
    Brushed = 6,
    /// Metallic flakes (a normal and a mask).
    Flakes = 7,
    /// Wood rings.
    Wood = 8,
    /// Marble veins.
    Marble = 9,
}

/// What one procedural output carries.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub enum ProcOutput {
    /// A scalar in x.
    Value,
    /// A colour in xyz, alpha 1 in w.
    Colour,
    /// A vector in xyz.
    Vector,
    /// A world normal in xyz; zero means "leave the normal".
    Normal,
}

impl ProcKind {
    /// Every kind in flag order.
    pub const ALL: [ProcKind; 10] = [
        ProcKind::Noise,
        ProcKind::Fbm,
        ProcKind::Voronoi,
        ProcKind::Checker,
        ProcKind::Gradient,
        ProcKind::Wave,
        ProcKind::Brushed,
        ProcKind::Flakes,
        ProcKind::Wood,
        ProcKind::Marble,
    ];

    /// Kind from its flag value.
    pub fn from_u8(v: u8) -> Option<ProcKind> {
        Self::ALL.get(v as usize).copied()
    }

    /// Graph node id of the kind.
    pub fn id(self) -> &'static str {
        match self {
            ProcKind::Noise => "noise",
            ProcKind::Fbm => "fbm",
            ProcKind::Voronoi => "voronoi",
            ProcKind::Checker => "checker",
            ProcKind::Gradient => "gradient",
            ProcKind::Wave => "wave",
            ProcKind::Brushed => "brushed",
            ProcKind::Flakes => "flakes",
            ProcKind::Wood => "wood",
            ProcKind::Marble => "marble",
        }
    }

    /// Outputs in index order (the `output` argument of `procedural`).
    pub fn outputs(self) -> &'static [ProcOutput] {
        use ProcOutput::*;
        match self {
            ProcKind::Noise | ProcKind::Fbm | ProcKind::Gradient | ProcKind::Wave => &[Value, Colour],
            ProcKind::Voronoi => &[Value, Colour, Vector],
            ProcKind::Checker | ProcKind::Wood | ProcKind::Marble => &[Colour, Value],
            ProcKind::Brushed => &[Value],
            ProcKind::Flakes => &[Normal, Value, Colour],
        }
    }
}

/// Evaluates output `output` of a procedural. `args[0]` is the coordinate (xyz, footprint in w), then the kind's
/// inputs in catalogue order (floats in x, colours in xyz), then the settings vector (seed, mode 1, mode 2, 0).
pub fn procedural(kind: ProcKind, output: u32, args: &[[f32; 4]]) -> [f32; 4] {
    let at = |i: usize| args.get(i).copied().unwrap_or([0.0; 4]);
    match kind {
        ProcKind::Noise => noise::noise(output, at),
        ProcKind::Fbm => noise::fbm(output, at),
        ProcKind::Voronoi => cells::voronoi(output, at),
        ProcKind::Checker => patterns::checker(output, at),
        ProcKind::Gradient => patterns::gradient(output, at),
        ProcKind::Wave => patterns::wave(output, at),
        ProcKind::Brushed => patterns::brushed(at),
        ProcKind::Flakes => cells::flakes(output, at),
        ProcKind::Wood => patterns::wood(output, at),
        _ => match kind.outputs().get(output as usize) {
            Some(ProcOutput::Value) | Some(ProcOutput::Colour) => [0.5, 0.5, 0.5, 1.0],
            Some(ProcOutput::Vector) => at(0),
            Some(ProcOutput::Normal) | None => [0.0; 4],
        },
    }
}
