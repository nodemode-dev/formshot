use crate::error::CoreError;
use core::fmt;
use core::str::FromStr;

/// Length unit of imported or stored geometry; the engine itself works in metres.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash)]
pub enum LengthUnit {
    /// Source did not say; treated as metres.
    #[default]
    Unspecified,
    /// 0.001 m.
    Millimetre,
    /// 0.01 m.
    Centimetre,
    /// 1 m.
    Metre,
    /// 0.0254 m.
    Inch,
    /// 0.3048 m.
    Foot,
}

impl LengthUnit {
    /// Every unit in display order.
    pub const ALL: [LengthUnit; 6] = [
        LengthUnit::Unspecified,
        LengthUnit::Millimetre,
        LengthUnit::Centimetre,
        LengthUnit::Metre,
        LengthUnit::Inch,
        LengthUnit::Foot,
    ];

    /// Metres per one of this unit (Unspecified is 1).
    pub const fn to_metres(self) -> f64 {
        match self {
            LengthUnit::Unspecified | LengthUnit::Metre => 1.0,
            LengthUnit::Millimetre => 0.001,
            LengthUnit::Centimetre => 0.01,
            LengthUnit::Inch => 0.0254,
            LengthUnit::Foot => 0.3048,
        }
    }

    /// Metres per one of this unit as f32.
    pub const fn to_metres_f32(self) -> f32 {
        self.to_metres() as f32
    }

    /// Converts `value` from `self` into `to`.
    pub fn convert(self, value: f64, to: LengthUnit) -> f64 {
        value * self.to_metres() / to.to_metres()
    }

    /// Short stable name: unspecified, mm, cm, m, in, ft.
    pub const fn as_str(self) -> &'static str {
        match self {
            LengthUnit::Unspecified => "unspecified",
            LengthUnit::Millimetre => "mm",
            LengthUnit::Centimetre => "cm",
            LengthUnit::Metre => "m",
            LengthUnit::Inch => "in",
            LengthUnit::Foot => "ft",
        }
    }
}

impl fmt::Display for LengthUnit {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(self.as_str())
    }
}

impl FromStr for LengthUnit {
    type Err = CoreError;
    fn from_str(s: &str) -> Result<Self, CoreError> {
        match s.trim().to_ascii_lowercase().as_str() {
            "" | "unspecified" | "none" | "unknown" => Ok(LengthUnit::Unspecified),
            "mm" | "millimetre" | "millimeter" | "millimetres" | "millimeters" => Ok(LengthUnit::Millimetre),
            "cm" | "centimetre" | "centimeter" | "centimetres" | "centimeters" => Ok(LengthUnit::Centimetre),
            "m" | "metre" | "meter" | "metres" | "meters" => Ok(LengthUnit::Metre),
            "in" | "inch" | "inches" | "\"" => Ok(LengthUnit::Inch),
            "ft" | "foot" | "feet" | "'" => Ok(LengthUnit::Foot),
            _ => Err(CoreError::UnknownUnit(s.to_string())),
        }
    }
}
