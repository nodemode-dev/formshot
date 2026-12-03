#include "bindings.wgsl"
#include "features.wgsl"

const LT_IES: u32 = 1u;
const LT_LIT: u32 = 2u;
const LT_CAST: u32 = 4u;
const LT_LAMP_FLOATS: u32 = 16u;
const LT_PIN_FLOATS: u32 = 20u;
const LT_MASK_BITS: u32 = 16u;
const LT_IES_VERTICAL: u32 = 361u;

struct LampExtra {
    flags: u32,
    spread: f32,
    softness: f32,
    ies: u32,
    ies_rotation: f32,
    ies_scale: f32,
    lit: u32,
    shadow: u32,
    x: vec3<f32>,
    y: vec3<f32>,
}

struct PinRecord {
    direction: vec3<f32>,
    disc: bool,
    tangent: vec3<f32>,
    half_w: f32,
    bitangent: vec3<f32>,
    half_h: f32,
    radiance: vec3<f32>,
    softness: f32,
    camera: bool,
}

struct DomeRecord {
    centre: vec3<f32>,
    radius: f32,
    projection: vec3<f32>,
    ground: bool,
    valid: bool,
}

struct BackRecord {
    backplate: u32,
    fit: u32,
    backplate_intensity: f32,
    background: u32,
    cos_r: f32,
    sin_r: f32,
    background_intensity: f32,
    reflections: bool,
    valid: bool,
}

fn lt_present() -> bool {
    return USE_LIGHTING && frame.lighting != NONE;
}

fn lt_at(o: u32) -> f32 {
    return tables[frame.lighting + o];
}

fn lt_u(o: u32) -> u32 {
    return u32(lt_at(o));
}

fn lt_v3(o: u32) -> vec3<f32> {
    return vec3<f32>(lt_at(o), lt_at(o + 1u), lt_at(o + 2u));
}

fn lt_index(o: u32) -> u32 {
    let v = lt_at(o);
    if v < 0.0 {
        return NONE;
    }
    return u32(v);
}

fn lt_lamp_count() -> u32 {
    if !lt_present() {
        return 0u;
    }
    return lt_u(1u);
}

fn lt_pin_count() -> u32 {
    if !lt_present() {
        return 0u;
    }
    return lt_u(3u);
}

fn lt_mask_words() -> u32 {
    if !lt_present() {
        return 0u;
    }
    return lt_u(7u);
}

fn lt_no_lamp() -> LampExtra {
    return LampExtra(0u, 0.0, 0.0, 0u, 0.0, 1.0, 0u, 0u, vec3<f32>(0.0), vec3<f32>(0.0));
}

fn lt_lamp(i: u32) -> LampExtra {
    if i >= lt_lamp_count() {
        return lt_no_lamp();
    }
    let o = lt_u(2u) + i * LT_LAMP_FLOATS;
    return LampExtra(lt_u(o), lt_at(o + 1u), lt_at(o + 2u), lt_u(o + 3u), lt_at(o + 4u), lt_at(o + 5u), lt_u(o + 6u), lt_u(o + 7u), lt_v3(o + 8u), lt_v3(o + 12u));
}

fn lt_mask_contains(offset: u32, inst: u32) -> bool {
    if inst / LT_MASK_BITS >= lt_mask_words() {
        return false;
    }
    let w = lt_u(offset + inst / LT_MASK_BITS);
    return ((w >> (inst % LT_MASK_BITS)) & 1u) != 0u;
}

fn lt_lights(e: LampExtra, inst: u32) -> bool {
    if (e.flags & LT_LIT) == 0u {
        return true;
    }
    return lt_mask_contains(e.lit, inst);
}

fn lt_casts(e: LampExtra, inst: u32) -> bool {
    if (e.flags & LT_CAST) == 0u {
        return true;
    }
    return lt_mask_contains(e.shadow, inst);
}

fn lt_ies_rows(offset: u32) -> u32 {
    return lt_u(offset);
}

fn lt_ies_value(offset: u32, h: u32, v: u32) -> f32 {
    return lt_at(offset + 1u + h * LT_IES_VERTICAL + v);
}

fn lt_pin(i: u32) -> PinRecord {
    let o = lt_u(4u) + i * LT_PIN_FLOATS;
    return PinRecord(lt_v3(o), lt_at(o + 9u) != 0.0, lt_v3(o + 3u), lt_at(o + 10u), lt_v3(o + 6u), lt_at(o + 11u), lt_v3(o + 13u), lt_at(o + 12u), lt_at(o + 16u) != 0.0);
}

fn lt_dome() -> DomeRecord {
    if !lt_present() || lt_u(5u) == 0u {
        return DomeRecord(vec3<f32>(0.0), 0.0, vec3<f32>(0.0), false, false);
    }
    let o = lt_u(5u);
    return DomeRecord(lt_v3(o), lt_at(o + 3u), lt_v3(o + 4u), lt_at(o + 7u) != 0.0, true);
}

fn lt_back() -> BackRecord {
    if !lt_present() || lt_u(6u) == 0u {
        return BackRecord(NONE, 0u, 0.0, NONE, 1.0, 0.0, 0.0, false, false);
    }
    let o = lt_u(6u);
    return BackRecord(lt_index(o), lt_u(o + 1u), lt_at(o + 2u), lt_index(o + 3u), lt_at(o + 4u), lt_at(o + 5u), lt_at(o + 6u), lt_at(o + 7u) != 0.0, true);
}
