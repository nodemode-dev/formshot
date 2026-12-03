use crate::compile::{compile_material, TextureTable};
use crate::error::Result;
use crate::material::{Material, TextureRef};
use crate::snapshot::RenderTexture;
use fsh_core::{TextureKey, Vec2, Vec3};
use fsh_materials::{HitContext, Program, TextureSampler, MAX_UV_SETS};
use std::collections::BTreeMap;

/// Smallest preview map size.
pub const PREVIEW_MIN: u32 = 16;
/// Largest preview map size.
pub const PREVIEW_MAX: u32 = 512;

/// Small maps baked in uv space for the window's raster material view; RGBA8, row 0 at v = 1.
#[derive(Clone, Debug, PartialEq)]
pub struct PreviewMaps {
    /// Width and height in pixels.
    pub size: u32,
    /// The material has nothing varying; the maps are flat.
    pub constant: bool,
    /// The compiled program (its `base` holds the constant values).
    pub program: Program,
    /// Textures the program samples, by index (build the sampler for this list).
    pub textures: Vec<RenderTexture>,
    /// Base colour, sRGB encoded, opacity in alpha.
    pub base_color: Vec<u8>,
    /// Specular roughness, linear grey.
    pub roughness: Vec<u8>,
    /// Metalness, linear grey.
    pub metalness: Vec<u8>,
    /// Tangent-space normal, `0.5 + 0.5 n`.
    pub normal: Vec<u8>,
}

fn byte(v: f32) -> u8 {
    (v.clamp(0.0, 1.0) * 255.0 + 0.5) as u8
}

/// The hit used for preview pixel (x, y): a 1 m square in the object XY plane facing +Z, uv from the pixel centre.
pub fn preview_hit(x: u32, y: u32, size: u32) -> HitContext {
    let s = size.max(1) as f32;
    let u = (x as f32 + 0.5) / s;
    let v = 1.0 - (y as f32 + 0.5) / s;
    let p = Vec3::new(u - 0.5, v - 0.5, 0.0);
    HitContext {
        p,
        p_object: p,
        uv: [Vec2::new(u, v); MAX_UV_SETS],
        uv_count: 1,
        tangent: Vec3::X,
        tangent_sign: 1.0,
        footprint: 1.0 / s,
        ..HitContext::default()
    }
}

/// Bakes base colour, roughness, metalness and normal maps of a material with the CPU interpreter.
pub fn bake_preview(
    m: &Material,
    doc_textures: &BTreeMap<TextureKey, TextureRef>,
    size: u32,
    sampler: &dyn TextureSampler,
) -> Result<PreviewMaps> {
    let size = size.clamp(PREVIEW_MIN, PREVIEW_MAX);
    let mut table = TextureTable::new(doc_textures);
    let program = compile_material(m, &mut table)?;
    let n = (size * size * 4) as usize;
    let (mut base, mut rough, mut metal, mut normal) = (vec![0u8; n], vec![0u8; n], vec![0u8; n], vec![0u8; n]);
    for y in 0..size {
        for x in 0..size {
            let s = program.evaluate(&preview_hit(x, y, size), sampler);
            let i = ((y * size + x) * 4) as usize;
            let c = s.inputs.base_color.to_srgb8();
            base[i..i + 4].copy_from_slice(&[c[0], c[1], c[2], byte(s.inputs.opacity)]);
            let r = byte(s.inputs.specular_roughness);
            rough[i..i + 4].copy_from_slice(&[r, r, r, 255]);
            let mt = byte(s.inputs.base_metalness);
            metal[i..i + 4].copy_from_slice(&[mt, mt, mt, 255]);
            let nn = s.normal;
            normal[i..i + 4].copy_from_slice(&[byte(0.5 + 0.5 * nn.x), byte(0.5 + 0.5 * nn.y), byte(0.5 + 0.5 * nn.z), 255]);
        }
    }
    Ok(PreviewMaps {
        size,
        constant: program.is_constant(),
        program,
        textures: table.list,
        base_color: base,
        roughness: rough,
        metalness: metal,
        normal,
    })
}
