//! Upload data for the BSDF energy-compensation tables: fsh-materials' tables packed into one f32 block that is
//! appended to the `tables` storage buffer after the environment.

use fsh_materials::energy_tables;

use crate::layout::{Frame, BSDF_NM, BSDF_NR, BSDF_NS, BSDF_NX, FRAME_BSDF_TABLES};

/// First header word, "FSBT" read as a little-endian u32.
pub const BSDF_TABLES_MAGIC: u32 = 0x5442_5346;
/// Layout version of the block.
pub const BSDF_TABLES_VERSION: u32 = 1;
/// Header length in floats; the tables follow it.
pub const BSDF_TABLES_HEADER: usize = 16;

/// The packed block. Header words hold u32 bit patterns (read them with `f32::to_bits`), except word 11, a float:
/// 0 magic, 1 version, 2 mu count, 3 roughness rows, 4 eta steps per side, 5 sheen rows, 6 cond offset,
/// 7 cond_avg offset, 8 diel offset, 9 sheen offset, 10 total floats, 11 eta_x_max, 12 to 15 zero.
/// Offsets are in floats from the start of the block. Table layouts (row-major, last index fastest):
/// cond `[roughness][mu]`, cond_avg `[roughness]`, diel `[side][eta][roughness][mu][E_R, E_T]`, sheen `[rough][mu]`.
#[derive(Clone, Debug, PartialEq)]
pub struct BsdfTables {
    /// Header and tables.
    pub data: Vec<f32>,
    /// Offset of the conductor table in `data`.
    pub cond: u32,
    /// Offset of the conductor row averages.
    pub cond_avg: u32,
    /// Offset of the dielectric table.
    pub diel: u32,
    /// Offset of the sheen table.
    pub sheen: u32,
}

impl BsdfTables {
    /// Packs fsh-materials' tables (building them on first use, about a second on one core).
    pub fn build() -> Self {
        let t = energy_tables();
        assert!(
            t.mu_count == BSDF_NM as usize
                && t.roughness_count == BSDF_NR as usize
                && t.eta_count == BSDF_NX as usize
                && t.sheen_count == BSDF_NS as usize,
            "fsh-materials table dimensions differ from the WGSL constants"
        );
        let cond = BSDF_TABLES_HEADER;
        let cond_avg = cond + t.cond.len();
        let diel = cond_avg + t.cond_avg.len();
        let sheen = diel + 2 * t.diel.len();
        let total = sheen + t.sheen.len();
        let mut data = Vec::with_capacity(total);
        let words = [
            BSDF_TABLES_MAGIC,
            BSDF_TABLES_VERSION,
            BSDF_NM,
            BSDF_NR,
            BSDF_NX,
            BSDF_NS,
            cond as u32,
            cond_avg as u32,
            diel as u32,
            sheen as u32,
            total as u32,
        ];
        data.extend(words.iter().map(|w| f32::from_bits(*w)));
        data.push(t.eta_x_max);
        data.resize(BSDF_TABLES_HEADER, 0.0);
        data.extend_from_slice(t.cond);
        data.extend_from_slice(t.cond_avg);
        data.extend(t.diel.iter().flat_map(|p| [p[0], p[1]]));
        data.extend_from_slice(t.sheen);
        Self { data, cond: cond as u32, cond_avg: cond_avg as u32, diel: diel as u32, sheen: sheen as u32 }
    }

    /// Floats in the block.
    pub fn len(&self) -> usize {
        self.data.len()
    }

    /// True for an empty block (never, once built).
    pub fn is_empty(&self) -> bool {
        self.data.is_empty()
    }

    /// Absolute offsets `[cond, cond_avg, diel, sheen]` when the block starts at float `base` of `tables`.
    pub fn offsets(&self, base: u32) -> [u32; 4] {
        [base + self.cond, base + self.cond_avg, base + self.diel, base + self.sheen]
    }

    /// Appends the block to the `tables` buffer contents and returns its absolute offsets.
    pub fn append_to(&self, tables: &mut Vec<f32>) -> [u32; 4] {
        let base = tables.len() as u32;
        tables.extend_from_slice(&self.data);
        self.offsets(base)
    }

    /// Writes the offsets into the frame and sets `FRAME_BSDF_TABLES`.
    pub fn set_frame(offsets: [u32; 4], f: &mut Frame) {
        f.bsdf_cond = offsets[0];
        f.bsdf_cond_avg = offsets[1];
        f.bsdf_diel = offsets[2];
        f.bsdf_sheen = offsets[3];
        f.flags |= FRAME_BSDF_TABLES;
    }
}
