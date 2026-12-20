use crate::error::{Result, SceneError};
use crate::ser;
use fsh_core::{Aabb, Vec2, Vec3, Vec4};
use serde::{Deserialize, Serialize};

/// Triangle mesh in metres; shared by key between parts.
#[derive(Clone, Debug, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct Mesh {
    /// Display name, usually the source object name.
    pub name: String,
    /// Vertex positions.
    #[serde(with = "ser::vec3_flat")]
    pub positions: Vec<Vec3>,
    /// Authored vertex normals; empty means none were authored (never regenerate over this).
    #[serde(with = "ser::vec3_flat")]
    pub normals: Vec<Vec3>,
    /// Any number of UV sets, each one entry per vertex.
    #[serde(with = "ser::uv_sets")]
    pub uvs: Vec<Vec<Vec2>>,
    /// Linear RGBA vertex colours; empty means none.
    #[serde(with = "ser::vec4_flat")]
    pub colours: Vec<Vec4>,
    /// Tangents (xyz plus handedness sign in w); empty means none.
    #[serde(with = "ser::vec4_flat")]
    pub tangents: Vec<Vec4>,
    /// Triangle list, three indices per triangle.
    pub indices: Vec<u32>,
    /// Authored strands: points per strand, in order over the positions; empty for a triangle mesh. A strand mesh has
    /// no triangles, and its colours and first uv set are per point.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub strands: Vec<u32>,
    /// Strand radius at every point, in the mesh's units; empty for a triangle mesh.
    #[serde(skip_serializing_if = "Vec::is_empty")]
    pub radii: Vec<f32>,
    #[serde(skip)]
    bounds: Aabb,
}

/// Most points a strand may have.
pub const MAX_STRAND_POINTS: u32 = 4096;

impl PartialEq for Mesh {
    fn eq(&self, o: &Self) -> bool {
        self.name == o.name
            && self.positions == o.positions
            && self.normals == o.normals
            && self.uvs == o.uvs
            && self.colours == o.colours
            && self.tangents == o.tangents
            && self.indices == o.indices
            && self.strands == o.strands
            && self.radii == o.radii
    }
}

impl Mesh {
    /// Builds a mesh from positions and indices, validating and caching bounds.
    pub fn new(name: impl Into<String>, positions: Vec<Vec3>, indices: Vec<u32>) -> Result<Self> {
        let mut m = Mesh { name: name.into(), positions, indices, ..Default::default() };
        m.validate()?;
        Ok(m)
    }

    /// A strand mesh: `counts` points per strand over `points`, with a radius per point.
    pub fn strands(name: impl Into<String>, points: Vec<Vec3>, counts: Vec<u32>, radii: Vec<f32>) -> Result<Self> {
        let mut m = Mesh { name: name.into(), positions: points, strands: counts, radii, ..Default::default() };
        m.validate()?;
        Ok(m)
    }

    /// True when the mesh holds strands instead of triangles.
    pub fn is_strands(&self) -> bool {
        !self.strands.is_empty()
    }

    /// Cached bounds of the positions (recomputed by `validate`).
    pub fn bounds(&self) -> Aabb {
        self.bounds
    }

    /// Number of vertices.
    pub fn vertex_count(&self) -> usize {
        self.positions.len()
    }

    /// Number of triangles.
    pub fn triangle_count(&self) -> usize {
        self.indices.len() / 3
    }

    /// True when normals were authored.
    pub fn has_normals(&self) -> bool {
        !self.normals.is_empty()
    }

    /// Vertex indices of triangle `t`.
    pub fn triangle(&self, t: usize) -> [u32; 3] {
        [self.indices[3 * t], self.indices[3 * t + 1], self.indices[3 * t + 2]]
    }

    /// Checks every attribute against the vertex count and recomputes the cached bounds.
    pub fn validate(&mut self) -> Result<()> {
        let n = self.positions.len();
        if n > u32::MAX as usize {
            return Err(SceneError::InvalidMesh(format!("{:?} has too many vertices", self.name)));
        }
        if self.positions.iter().any(|p| !p.is_finite()) {
            return Err(SceneError::InvalidMesh(format!("{:?} has a position that is not finite", self.name)));
        }
        let check = |what: &str, len: usize| -> Result<()> {
            if len != 0 && len != n {
                Err(SceneError::InvalidMesh(format!("{:?}: {what} has {len} entries for {n} vertices", self.name)))
            } else {
                Ok(())
            }
        };
        check("normals", self.normals.len())?;
        check("colours", self.colours.len())?;
        check("tangents", self.tangents.len())?;
        for (i, set) in self.uvs.iter().enumerate() {
            if set.len() != n {
                return Err(SceneError::InvalidMesh(format!(
                    "{:?}: uv set {i} has {} entries for {n} vertices",
                    self.name,
                    set.len()
                )));
            }
        }
        if self.normals.iter().any(|v| !v.is_finite())
            || self.colours.iter().any(|v| !v.is_finite())
            || self.tangents.iter().any(|v| !v.is_finite())
            || self.uvs.iter().flatten().any(|v| !v.is_finite())
        {
            return Err(SceneError::InvalidMesh(format!("{:?} has an attribute that is not finite", self.name)));
        }
        if !self.indices.len().is_multiple_of(3) {
            return Err(SceneError::InvalidMesh(format!(
                "{:?}: index count {} is not a multiple of 3",
                self.name,
                self.indices.len()
            )));
        }
        if let Some(bad) = self.indices.iter().find(|&&i| i as usize >= n) {
            return Err(SceneError::InvalidMesh(format!("{:?}: index {bad} is out of range for {n} vertices", self.name)));
        }
        self.validate_strands()?;
        self.bounds = Aabb::from_points(&self.positions);
        Ok(())
    }

    fn validate_strands(&self) -> Result<()> {
        let bad = |why: String| Err(SceneError::InvalidMesh(format!("{:?}: {why}", self.name)));
        if self.strands.is_empty() {
            return if self.radii.is_empty() { Ok(()) } else { bad("radii without strands".into()) };
        }
        if !self.indices.is_empty() {
            return bad("a strand mesh has no triangles".into());
        }
        if let Some(c) = self.strands.iter().find(|c| !(2..=MAX_STRAND_POINTS).contains(*c)) {
            return bad(format!("a strand has {c} points (2 to {MAX_STRAND_POINTS})"));
        }
        let total: u64 = self.strands.iter().map(|c| u64::from(*c)).sum();
        if total != self.positions.len() as u64 {
            return bad(format!("the strands hold {total} points for {} positions", self.positions.len()));
        }
        if self.radii.len() != self.positions.len() {
            return bad(format!("radii has {} entries for {} points", self.radii.len(), self.positions.len()));
        }
        if self.radii.iter().any(|r| !r.is_finite() || *r < 0.0) {
            return bad("a radius is negative or not finite".into());
        }
        Ok(())
    }

    /// Fills `normals` with area-weighted smooth normals; only call when none were authored.
    pub fn compute_normals(&mut self) {
        let mut acc = vec![Vec3::ZERO; self.positions.len()];
        for t in self.indices.as_chunks::<3>().0 {
            let (a, b, c) = (t[0] as usize, t[1] as usize, t[2] as usize);
            if a >= acc.len() || b >= acc.len() || c >= acc.len() {
                continue;
            }
            let n = (self.positions[b] - self.positions[a]).cross(self.positions[c] - self.positions[a]);
            acc[a] += n;
            acc[b] += n;
            acc[c] += n;
        }
        self.normals = acc.into_iter().map(|n| n.normalize_or(Vec3::Y)).collect();
    }
}
