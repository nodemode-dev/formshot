use fsh_materials::medium::{subsurface_medium, transmission_medium};
use fsh_scene::{RenderSnapshot, SurfaceParams};

use crate::layout::{Instance, Material, MEDIUM_STACK, MED_INTERIOR, MED_NESTS, MED_NULL, MED_SCATTERS, MED_SOLID, MED_SSS};

/// Index of refraction within which a transmissive boundary counts as index-matched, as on the CPU.
const NULL_IOR: f32 = 1e-3;

/// Writes the medium block of a material record from the material's parameters, exactly as fsh-render-cpu's
/// `Medium::of` reads them: a closed transmissive solid with its priority and index, the interior of a transmission
/// depth above 0, the subsurface walk of a subsurface weight above 0 and the index-matched boundary flag.
pub fn set_medium(r: &mut Material, p: &SurfaceParams) {
    let solid = p.transmission_weight > 0.0 && !p.geometry_thin_walled;
    let mut flags = 0;
    if solid {
        flags |= MED_SOLID;
        if p.medium_priority > 0 {
            flags |= MED_NESTS;
        }
        if let Some(c) = transmission_medium(p.transmission_color, p.transmission_depth, p.transmission_scatter, p.transmission_scatter_anisotropy) {
            flags |= MED_INTERIOR;
            if c.scatters() {
                flags |= MED_SCATTERS;
            }
            r.interior_a = c.sigma_a.to_array();
            r.interior_s = c.sigma_s.to_array();
            r.interior_g = c.g;
        }
        if p.transmission_weight >= 1.0 && (p.specular_ior - 1.0).abs() < NULL_IOR && p.coat_weight <= 0.0 && p.geometry_opacity >= 1.0 {
            flags |= MED_NULL;
        }
    }
    if p.subsurface_weight > 0.0 && !p.geometry_thin_walled {
        let c = subsurface_medium(p.subsurface_color, p.subsurface_radius, p.subsurface_radius_scale, p.subsurface_scatter_anisotropy);
        flags |= MED_SSS;
        r.sss_a = c.sigma_a.to_array();
        r.sss_s = c.sigma_s.to_array();
        r.sss_g = c.g;
        r.sss_weight = p.subsurface_weight.clamp(0.0, 1.0);
    }
    r.medium_ior = if p.specular_ior.is_finite() { p.specular_ior.clamp(1.0, 4.0) } else { 1.0 };
    r.medium_priority = if solid { p.medium_priority } else { 0 };
    r.medium_flags = flags;
}

/// True when a placed instance wears a material record that puts a medium, nesting or a subsurface walk into the
/// scene (`USE_MEDIA`); materials the document holds but no part wears do not switch the kernel variant.
pub fn uses_media(records: &[Material], instances: &[Instance]) -> bool {
    instances
        .iter()
        .filter_map(|i| records.get(i.material as usize))
        .any(|m| m.medium_flags & (MED_NESTS | MED_INTERIOR | MED_SSS) != 0)
}

fn pushes(p: &SurfaceParams) -> bool {
    let solid = p.transmission_weight > 0.0 && !p.geometry_thin_walled;
    let interior = solid && p.transmission_depth.is_finite() && p.transmission_depth > 0.0;
    (solid && (interior || p.medium_priority > 0)) || (p.subsurface_weight > 0.0 && !p.geometry_thin_walled)
}

/// Most parts whose world bounds share one point among the parts that put an entry on a path's medium stack (closed
/// solids that nest or hold a medium, and subsurface parts). Bounds contain their parts, so a path is never inside
/// more such parts at once than this, except through open meshes.
pub fn stack_depth(s: &RenderSnapshot) -> usize {
    let mut boxes: Vec<([f32; 3], [f32; 3])> = Vec::new();
    for inst in &s.instances {
        let Some(m) = s.materials.get(inst.material.index()).or_else(|| s.materials.get(s.default_material.index())) else { continue };
        if !pushes(&m.params) {
            continue;
        }
        let b = inst.bounds;
        if b.min.x <= b.max.x {
            boxes.push((b.min.to_array(), b.max.to_array()));
        }
    }
    deepest(&boxes)
}

/// Largest number of boxes sharing a point. Boxes that share a point share one whose coordinates are each some box's
/// lower corner, so those candidates are counted (above `EXACT_BOXES` boxes the bound counts, per box, the boxes it
/// touches instead).
fn deepest(boxes: &[([f32; 3], [f32; 3])]) -> usize {
    const EXACT_BOXES: usize = 48;
    let inside = |b: &([f32; 3], [f32; 3]), k: usize, v: f32| b.0[k] <= v && v <= b.1[k];
    if boxes.len() > EXACT_BOXES {
        let touch = |a: &([f32; 3], [f32; 3]), b: &([f32; 3], [f32; 3])| (0..3).all(|k| a.0[k] <= b.1[k] && b.0[k] <= a.1[k]);
        return boxes.iter().map(|a| boxes.iter().filter(|b| touch(a, b)).count()).max().unwrap_or(0);
    }
    let mut best = 0;
    for bx in boxes {
        let x = bx.0[0];
        let sx: Vec<_> = boxes.iter().filter(|b| inside(b, 0, x)).collect();
        for by in &sx {
            let y = by.0[1];
            let sy: Vec<_> = sx.iter().filter(|b| inside(b, 1, y)).collect();
            for bz in &sy {
                let z = bz.0[2];
                best = best.max(sy.iter().filter(|b| inside(b, 2, z)).count());
            }
        }
    }
    best
}

/// True when the kernel's medium stack holds every set of media a path of this scene can be inside at once.
pub fn stack_fits(s: &RenderSnapshot) -> bool {
    stack_depth(s) <= MEDIUM_STACK as usize
}
