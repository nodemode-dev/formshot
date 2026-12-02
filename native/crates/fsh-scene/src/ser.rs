//! Serde helpers for fsh-core types, used through `#[serde(with = "...")]`.

use fsh_core::{DocKey, Quat, Rgb, Vec2, Vec3, Vec4};
use serde::{Deserialize, Deserializer, Serialize, Serializer};
use std::collections::BTreeMap;

/// A document key as a plain integer.
pub mod key {
    use super::*;
    pub fn serialize<K: DocKey, S: Serializer>(k: &K, s: S) -> Result<S::Ok, S::Error> {
        s.serialize_u64(k.raw())
    }
    pub fn deserialize<'de, K: DocKey, D: Deserializer<'de>>(d: D) -> Result<K, D::Error> {
        u64::deserialize(d).map(K::from_raw)
    }
}

/// An optional document key as an integer or null.
pub mod key_opt {
    use super::*;
    pub fn serialize<K: DocKey, S: Serializer>(k: &Option<K>, s: S) -> Result<S::Ok, S::Error> {
        k.map(|k| k.raw()).serialize(s)
    }
    pub fn deserialize<'de, K: DocKey, D: Deserializer<'de>>(d: D) -> Result<Option<K>, D::Error> {
        Ok(Option::<u64>::deserialize(d)?.map(K::from_raw))
    }
}

/// A list of document keys as integers.
pub mod key_vec {
    use super::*;
    pub fn serialize<K: DocKey, S: Serializer>(k: &[K], s: S) -> Result<S::Ok, S::Error> {
        s.collect_seq(k.iter().map(|k| k.raw()))
    }
    pub fn deserialize<'de, K: DocKey, D: Deserializer<'de>>(d: D) -> Result<Vec<K>, D::Error> {
        Ok(Vec::<u64>::deserialize(d)?.into_iter().map(K::from_raw).collect())
    }
}

/// An ordered map from document key to value, with decimal keys in JSON.
pub mod key_map {
    use super::*;
    pub fn serialize<K: DocKey + Ord, V: Serialize, S: Serializer>(m: &BTreeMap<K, V>, s: S) -> Result<S::Ok, S::Error> {
        s.collect_map(m.iter().map(|(k, v)| (k.raw(), v)))
    }
    pub fn deserialize<'de, K: DocKey + Ord, V: Deserialize<'de>, D: Deserializer<'de>>(
        d: D,
    ) -> Result<BTreeMap<K, V>, D::Error> {
        Ok(BTreeMap::<u64, V>::deserialize(d)?.into_iter().map(|(k, v)| (K::from_raw(k), v)).collect())
    }
}

/// `Vec3` as `[x, y, z]`.
pub mod vec3 {
    use super::*;
    pub fn serialize<S: Serializer>(v: &Vec3, s: S) -> Result<S::Ok, S::Error> {
        [v.x, v.y, v.z].serialize(s)
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Vec3, D::Error> {
        let a = <[f32; 3]>::deserialize(d)?;
        Ok(Vec3::new(a[0], a[1], a[2]))
    }
}

/// `Option<Vec3>` as `[x, y, z]` or null.
pub mod vec3_opt {
    use super::*;
    pub fn serialize<S: Serializer>(v: &Option<Vec3>, s: S) -> Result<S::Ok, S::Error> {
        v.map(|v| [v.x, v.y, v.z]).serialize(s)
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Option<Vec3>, D::Error> {
        Ok(Option::<[f32; 3]>::deserialize(d)?.map(|a| Vec3::new(a[0], a[1], a[2])))
    }
}

/// `Quat` as `[x, y, z, w]`.
pub mod quat {
    use super::*;
    pub fn serialize<S: Serializer>(q: &Quat, s: S) -> Result<S::Ok, S::Error> {
        [q.x, q.y, q.z, q.w].serialize(s)
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Quat, D::Error> {
        let a = <[f32; 4]>::deserialize(d)?;
        Ok(Quat::new(a[0], a[1], a[2], a[3]))
    }
}

/// `Rgb` as `[r, g, b]` (ACEScg linear).
pub mod rgb {
    use super::*;
    pub fn serialize<S: Serializer>(c: &Rgb, s: S) -> Result<S::Ok, S::Error> {
        [c.r, c.g, c.b].serialize(s)
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Rgb, D::Error> {
        let a = <[f32; 3]>::deserialize(d)?;
        Ok(Rgb::new(a[0], a[1], a[2]))
    }
}

/// `Option<Rgb>` as `[r, g, b]` or null.
pub mod rgb_opt {
    use super::*;
    pub fn serialize<S: Serializer>(c: &Option<Rgb>, s: S) -> Result<S::Ok, S::Error> {
        c.map(|c| [c.r, c.g, c.b]).serialize(s)
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Option<Rgb>, D::Error> {
        Ok(Option::<[f32; 3]>::deserialize(d)?.map(|a| Rgb::new(a[0], a[1], a[2])))
    }
}

/// `LengthUnit` as its short name (mm, cm, m, in, ft, unspecified).
pub mod unit {
    use super::*;
    use fsh_core::LengthUnit;
    pub fn serialize<S: Serializer>(u: &LengthUnit, s: S) -> Result<S::Ok, S::Error> {
        s.serialize_str(u.as_str())
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<LengthUnit, D::Error> {
        let name = String::deserialize(d)?;
        name.parse().map_err(serde::de::Error::custom)
    }
}

fn unflatten<E: serde::de::Error, T>(flat: Vec<f32>, n: usize, f: impl Fn(&[f32]) -> T) -> Result<Vec<T>, E> {
    if n == 0 || !flat.len().is_multiple_of(n) {
        return Err(E::custom(format!("flat array length {} is not a multiple of {n}", flat.len())));
    }
    Ok(flat.chunks_exact(n).map(f).collect())
}

/// `Vec<Vec3>` as one flat number array.
pub mod vec3_flat {
    use super::*;
    pub fn serialize<S: Serializer>(v: &[Vec3], s: S) -> Result<S::Ok, S::Error> {
        s.collect_seq(v.iter().flat_map(|v| [v.x, v.y, v.z]))
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Vec<Vec3>, D::Error> {
        unflatten::<D::Error, _>(Vec::<f32>::deserialize(d)?, 3, |c| Vec3::new(c[0], c[1], c[2]))
    }
}

/// `Vec<Vec4>` as one flat number array.
pub mod vec4_flat {
    use super::*;
    pub fn serialize<S: Serializer>(v: &[Vec4], s: S) -> Result<S::Ok, S::Error> {
        s.collect_seq(v.iter().flat_map(|v| [v.x, v.y, v.z, v.w]))
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Vec<Vec4>, D::Error> {
        unflatten::<D::Error, _>(Vec::<f32>::deserialize(d)?, 4, |c| Vec4::new(c[0], c[1], c[2], c[3]))
    }
}

/// `Vec<Vec<Vec2>>` (UV sets) as a list of flat number arrays.
pub mod uv_sets {
    use super::*;
    pub fn serialize<S: Serializer>(v: &[Vec<Vec2>], s: S) -> Result<S::Ok, S::Error> {
        let flat: Vec<Vec<f32>> = v.iter().map(|set| set.iter().flat_map(|p| [p.x, p.y]).collect()).collect();
        flat.serialize(s)
    }
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Vec<Vec<Vec2>>, D::Error> {
        let sets = Vec::<Vec<f32>>::deserialize(d)?;
        let mut out = Vec::with_capacity(sets.len());
        for set in sets {
            out.push(unflatten::<D::Error, _>(set, 2, |c| Vec2::new(c[0], c[1]))?);
        }
        Ok(out)
    }
}
