use std::sync::Arc;

use fsh_scene::lighting::{BackplateFit, IesTable, InstanceMask, RenderIesScale, IES_VERTICAL};
use fsh_scene::RenderSnapshot;

use crate::layout::NONE;

/// Version word of the lighting block header.
pub const LIGHTING_VERSION: u32 = 1;
/// Floats of the block header.
pub const HEADER_FLOATS: usize = 8;
/// Floats of one lamp record.
pub const LAMP_FLOATS: usize = 16;
/// Floats of one pin record.
pub const PIN_FLOATS: usize = 20;
/// Floats of the dome record.
pub const DOME_FLOATS: usize = 8;
/// Floats of the background record.
pub const BACK_FLOATS: usize = 8;
/// Lamp record flag: the lamp has an IES table at `ies_offset`.
pub const LAMP_IES: u32 = 1;
/// Lamp record flag: the lamp lights only the instances of the mask at `lit_offset`.
pub const LAMP_LIT: u32 = 2;
/// Lamp record flag: only the instances of the mask at `cast_offset` block the lamp's shadow rays.
pub const LAMP_CAST: u32 = 4;
/// Instances one mask float holds.
pub const MASK_BITS: usize = 16;

/// True when no lamp of the snapshot has spread, edge softness, an IES profile or links, and the environment has no
/// pin, dome, backplate or background image: the block is then left out (`Frame.lighting` is `NONE`).
pub fn is_neutral(snap: &RenderSnapshot) -> bool {
    let lamps = snap.lights.iter().all(|l| l.spread_exponent == 0.0 && l.edge_softness == 0.0 && l.ies.is_none() && l.links.is_none());
    let g = &snap.lighting;
    lamps && g.pins.is_empty() && g.dome.is_none() && g.backplate.is_none() && g.background_image.is_none()
}

/// The table of IES profile `profile`, the uniform stand-in when the renderer was not given it.
pub fn ies_table<'a>(tables: &'a [Arc<IesTable>], profile: u32, uniform: &'a IesTable) -> &'a IesTable {
    tables.get(profile as usize).map_or(uniform, |t| t.as_ref())
}

/// The factor `I = emission * D * scale` uses: 1 for Peak, `1 / flux_per_peak` for Flux, `peak_candela` for File.
pub fn ies_scale(scale: RenderIesScale, table: &IesTable) -> f32 {
    match scale {
        RenderIesScale::Peak => 1.0,
        RenderIesScale::Flux => 1.0 / table.flux_per_peak.max(1.0e-12),
        RenderIesScale::File => table.peak_candela,
    }
}

fn exact(v: usize) -> f32 {
    v as f32
}

fn mask_floats(mask: &InstanceMask, instance_ids: &[u32], words: usize) -> Vec<f32> {
    let mut out = vec![0u32; words];
    for (g, &id) in instance_ids.iter().enumerate() {
        if mask.contains(id as usize) {
            out[g / MASK_BITS] |= 1 << (g % MASK_BITS);
        }
    }
    out.into_iter().map(|w| w as f32).collect()
}

fn fit_code(fit: BackplateFit) -> f32 {
    match fit {
        BackplateFit::Fill => 0.0,
        BackplateFit::Fit => 1.0,
        BackplateFit::Stretch => 2.0,
    }
}

/// The lighting block of section 5 of the lighting seams, offsets relative to its start. `sources[k]` is the snapshot
/// light behind GPU light record `k` (`None` for the sky's sun and the emissive group, which get zero records);
/// `instance_ids[g]` is the snapshot instance of GPU instance `g` (masks are indexed by GPU instance); `ies` holds one
/// table per `snap.lighting.ies` entry (a missing one stands as `IesTable::uniform()`). `None` when the snapshot's
/// lighting is neutral.
pub fn build(snap: &RenderSnapshot, sources: &[Option<usize>], instance_ids: &[u32], ies: &[Arc<IesTable>]) -> Option<Vec<f32>> {
    if is_neutral(snap) {
        return None;
    }
    let g = &snap.lighting;
    let uniform = IesTable::uniform();
    let mask_words = instance_ids.len().div_ceil(MASK_BITS);
    let lamp_offset = HEADER_FLOATS;
    let pin_offset = lamp_offset + sources.len() * LAMP_FLOATS;
    let mut b = vec![0.0f32; pin_offset];
    for p in &g.pins {
        let d = p.direction.to_array();
        let t = p.tangent.to_array();
        let bt = p.bitangent.to_array();
        b.extend_from_slice(&[d[0], d[1], d[2], t[0], t[1], t[2], bt[0], bt[1], bt[2]]);
        b.extend_from_slice(&[p.disc as u32 as f32, p.half_width, p.half_height, p.softness]);
        b.extend_from_slice(&[p.radiance.r, p.radiance.g, p.radiance.b, p.camera as u32 as f32, 0.0, 0.0, 0.0]);
    }
    let mut dome_offset = 0;
    if let Some(d) = &g.dome {
        dome_offset = b.len();
        let c = d.centre.to_array();
        let p = d.projection.to_array();
        b.extend_from_slice(&[c[0], c[1], c[2], d.radius, p[0], p[1], p[2], d.ground as u32 as f32]);
    }
    let mut back_offset = 0;
    if g.backplate.is_some() || g.background_image.is_some() {
        back_offset = b.len();
        let mut r = [-1.0, 0.0, 0.0, -1.0, 1.0, 0.0, 0.0, 0.0];
        if let Some(p) = &g.backplate {
            r[0] = exact(p.texture as usize);
            r[1] = fit_code(p.fit);
            r[2] = p.intensity;
        }
        if let Some(i) = &g.background_image {
            let (s, c) = if i.rotation.is_finite() { i.rotation.sin_cos() } else { (0.0, 1.0) };
            r[3] = exact(i.texture as usize);
            r[4] = c;
            r[5] = s;
            r[6] = i.intensity;
            r[7] = i.reflections as u32 as f32;
        }
        b.extend_from_slice(&r);
    }
    let mut ies_at: Vec<(u32, usize)> = Vec::new();
    let mut masks_at: Vec<(u32, bool, usize)> = Vec::new();
    for (k, src) in sources.iter().enumerate() {
        let Some(l) = src.and_then(|i| snap.lights.get(i)) else { continue };
        let mut rec = [0.0f32; LAMP_FLOATS];
        let mut flags = 0u32;
        rec[1] = l.spread_exponent;
        rec[2] = l.edge_softness;
        if let Some(r) = &l.ies {
            let table = ies_table(ies, r.profile, &uniform);
            let at = match ies_at.iter().find(|(p, _)| *p == r.profile) {
                Some(&(_, at)) => at,
                None => {
                    let at = b.len();
                    b.push(exact(table.horizontal as usize));
                    let n = (table.horizontal * IES_VERTICAL) as usize;
                    b.extend(table.values.iter().copied().chain(std::iter::repeat(0.0)).take(n));
                    ies_at.push((r.profile, at));
                    at
                }
            };
            flags |= LAMP_IES;
            rec[3] = exact(at);
            rec[4] = r.rotation;
            rec[5] = ies_scale(r.scale, table);
            let (x, y) = (r.x.to_array(), r.y.to_array());
            rec[8..11].copy_from_slice(&x);
            rec[12..15].copy_from_slice(&y);
        }
        if let Some((set, links)) = l.links.and_then(|i| g.links.get(i as usize).map(|s| (i, s))) {
            for (lit, mask, flag, slot) in [(true, &links.lit, LAMP_LIT, 6), (false, &links.casts, LAMP_CAST, 7)] {
                let Some(m) = mask else { continue };
                let at = match masks_at.iter().find(|(s, w, _)| *s == set && *w == lit) {
                    Some(&(_, _, at)) => at,
                    None => {
                        let at = b.len();
                        b.extend(mask_floats(m, instance_ids, mask_words));
                        masks_at.push((set, lit, at));
                        at
                    }
                };
                flags |= flag;
                rec[slot] = exact(at);
            }
        }
        rec[0] = flags as f32;
        let o = lamp_offset + k * LAMP_FLOATS;
        b[o..o + LAMP_FLOATS].copy_from_slice(&rec);
    }
    let header = [
        LIGHTING_VERSION as f32,
        exact(sources.len()),
        exact(lamp_offset),
        exact(g.pins.len()),
        exact(pin_offset),
        exact(dome_offset),
        exact(back_offset),
        exact(mask_words),
    ];
    b[..HEADER_FLOATS].copy_from_slice(&header);
    Some(b)
}

/// Appends the block to `tables` and answers its float offset, or `NONE` when the lighting is neutral.
pub fn append(snap: &RenderSnapshot, sources: &[Option<usize>], instance_ids: &[u32], ies: &[Arc<IesTable>], tables: &mut Vec<f32>) -> u32 {
    match build(snap, sources, instance_ids, ies) {
        Some(block) => {
            let at = tables.len() as u32;
            tables.extend(block);
            at
        }
        None => NONE,
    }
}
