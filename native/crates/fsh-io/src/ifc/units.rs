use super::step::{at, Model, V};

fn prefix(v: &V) -> f64 {
    match v.enumeration() {
        Some(b"EXA") => 1e18,
        Some(b"PETA") => 1e15,
        Some(b"TERA") => 1e12,
        Some(b"GIGA") => 1e9,
        Some(b"MEGA") => 1e6,
        Some(b"KILO") => 1e3,
        Some(b"HECTO") => 1e2,
        Some(b"DECA") => 1e1,
        Some(b"DECI") => 1e-1,
        Some(b"CENTI") => 1e-2,
        Some(b"MILLI") => 1e-3,
        Some(b"MICRO") => 1e-6,
        Some(b"NANO") => 1e-9,
        Some(b"PICO") => 1e-12,
        Some(b"FEMTO") => 1e-15,
        Some(b"ATTO") => 1e-18,
        _ => 1.0,
    }
}

/// Scale of a unit to its SI base (metres, radians) and its unit type.
fn factor(m: &Model, k: u32, depth: usize) -> Option<(Vec<u8>, f64)> {
    if depth > 4 {
        return None;
    }
    let a = m.args(k);
    let kind = at(&a, 1).enumeration()?.to_vec();
    match m.type_name(k) {
        b"IFCSIUNIT" => Some((kind, prefix(at(&a, 2)))),
        b"IFCCONVERSIONBASEDUNIT" | b"IFCCONVERSIONBASEDUNITWITHOFFSET" => {
            let name = at(&a, 2).text().unwrap_or_default().to_ascii_uppercase();
            let (_, ma) = m.args_of(at(&a, 3))?;
            let value = at(&ma, 0).num()?;
            let base = m.find(at(&ma, 1).id()?).and_then(|u| factor(m, u, depth + 1)).map(|(_, f)| f).unwrap_or(1.0);
            let mut f = value * base;
            if kind == b"PLANEANGLEUNIT" && name.contains("DEGREE") && (f - std::f64::consts::PI / 180.0).abs() > 1e-4 {
                f = std::f64::consts::PI / 180.0;
            }
            (f.is_finite() && f > 0.0).then_some((kind, f))
        }
        _ => None,
    }
}

/// Metres per length unit and radians per plane angle unit, from the project's unit assignment; None when the
/// file declares no length unit.
pub(crate) fn units(m: &Model) -> (Option<f64>, f64) {
    let mut assignment = None;
    for &p in m.all("IFCPROJECT") {
        let a = m.args(p);
        if let Some(k) = at(&a, 8).id().and_then(|id| m.find(id)) {
            assignment = Some(k);
            break;
        }
    }
    let assignment = assignment.or_else(|| m.all("IFCUNITASSIGNMENT").first().copied());
    let mut length = None;
    let mut angle = 1.0;
    if let Some(ua) = assignment {
        let a = m.args(ua);
        for u in at(&a, 0).list() {
            let Some(k) = u.id().and_then(|id| m.find(id)) else { continue };
            match factor(m, k, 0) {
                Some((kind, f)) if kind == b"LENGTHUNIT" && length.is_none() => length = Some(f),
                Some((kind, f)) if kind == b"PLANEANGLEUNIT" => angle = f,
                _ => {}
            }
        }
    }
    (length, angle)
}
