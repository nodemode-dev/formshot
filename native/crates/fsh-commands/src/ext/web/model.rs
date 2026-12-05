//! The product as GLB: one export scene of the document whose material variants are the configurations, and the
//! nodes each configuration hides. When the export scene or its GLB writer cannot run, each distinct configuration
//! is written as its own basic GLB instead.

use crate::engine::State;
use crate::error::Result;
use crate::exchange::{build_scene, BuildOptions};
use fsh_io::export::{write_glb_scene, ExportMap, ExportMaterial, ExportScene, GlbOptions};
use fsh_scene::{Document, Editor};
use std::collections::{BTreeMap, BTreeSet};

/// The GLB files and what each configuration shows.
pub(super) struct Product {
    pub models: Vec<Vec<u8>>,
    pub model: Vec<usize>,
    pub variant: Vec<Option<usize>>,
    pub hidden: Vec<Vec<usize>>,
    pub variants: Vec<String>,
    pub with_variants: bool,
    pub warnings: Vec<String>,
}

fn with_document<T>(st: &mut State, doc: Document, f: impl FnOnce(&mut State) -> T) -> T {
    let saved = std::mem::replace(&mut st.editor, Editor::new(doc));
    let out = f(st);
    st.editor = saved;
    out
}

fn maps(m: &mut ExportMaterial) -> [&mut Option<ExportMap>; 13] {
    [
        &mut m.base_colour_map,
        &mut m.metallic_roughness_map,
        &mut m.occlusion_map,
        &mut m.normal_map,
        &mut m.emissive_map,
        &mut m.specular_map,
        &mut m.specular_colour_map,
        &mut m.transmission_map,
        &mut m.clearcoat_map,
        &mut m.clearcoat_roughness_map,
        &mut m.clearcoat_normal_map,
        &mut m.sheen_colour_map,
        &mut m.sheen_roughness_map,
    ]
}

fn merge_material(base: &mut ExportScene, from: &ExportScene, index: usize) -> usize {
    let Some(src) = from.materials.get(index) else { return default_material(base) };
    let mut m = src.clone();
    for slot in maps(&mut m) {
        let Some(map) = slot.as_mut() else { continue };
        let Some(img) = from.images.get(map.image) else {
            *slot = None;
            continue;
        };
        map.image = match base.images.iter().position(|i| i.bytes == img.bytes && i.mime == img.mime) {
            Some(k) => k,
            None => {
                let mut img = img.clone();
                let names: BTreeSet<&str> = base.images.iter().map(|i| i.name.as_str()).collect();
                if names.contains(img.name.as_str()) {
                    img.name = format!("c{}_{}", base.images.len(), img.name);
                }
                base.images.push(img);
                base.images.len() - 1
            }
        };
    }
    match base.materials.iter().position(|x| *x == m) {
        Some(k) => k,
        None => {
            base.materials.push(m);
            base.materials.len() - 1
        }
    }
}

fn default_material(base: &mut ExportScene) -> usize {
    let m = ExportMaterial { name: "Default".into(), ..ExportMaterial::default() };
    match base.materials.iter().position(|x| *x == m) {
        Some(k) => k,
        None => {
            base.materials.push(m);
            base.materials.len() - 1
        }
    }
}

fn with_seams(st: &mut State, configs: &[(String, Document)]) -> Result<Product> {
    let opts = BuildOptions { selection_only: false, hidden: true, variants: true, bake: true, bake_size: 1024, native: false };
    let mut base = build_scene(st, &opts)?;
    for n in base.nodes.iter_mut() {
        n.variants.clear();
    }
    let by_source: BTreeMap<u64, usize> = base.nodes.iter().enumerate().map(|(i, n)| (n.source_id, i)).collect();
    let each = BuildOptions { variants: false, ..opts.clone() };
    let mut hidden = Vec::with_capacity(configs.len());
    let mut warnings = Vec::new();
    for (c, (name, doc)) in configs.iter().enumerate() {
        let sc = with_document(st, doc.clone(), |st| build_scene(st, &each))?;
        let mut seen = BTreeSet::new();
        let mut off = Vec::new();
        for n in &sc.nodes {
            let Some(&bi) = by_source.get(&n.source_id) else {
                warnings.push(format!("{name}: the node {} is not in the product and is left out", n.name));
                continue;
            };
            seen.insert(bi);
            if !n.visible {
                off.push(bi);
            }
            if base.nodes[bi].mesh.is_some() {
                let m = match n.material {
                    Some(m) => merge_material(&mut base, &sc, m),
                    None => default_material(&mut base),
                };
                base.nodes[bi].variants.push((c, m));
            }
        }
        off.extend((0..base.nodes.len()).filter(|i| !seen.contains(i)));
        off.sort_unstable();
        off.dedup();
        hidden.push(off);
    }
    for n in base.nodes.iter_mut() {
        n.visible = true;
    }
    base.variants = configs.iter().map(|(n, _)| n.clone()).collect();
    warnings.extend(base.warnings.iter().cloned());
    let glb = write_glb_scene(&base, &GlbOptions::default())?;
    Ok(Product {
        models: vec![glb],
        model: vec![0; configs.len()],
        variant: (0..configs.len()).map(Some).collect(),
        hidden,
        variants: base.variants.clone(),
        with_variants: true,
        warnings,
    })
}

fn basic(configs: &[(String, Document)]) -> Result<Product> {
    let mut models: Vec<Vec<u8>> = Vec::new();
    let mut model = Vec::with_capacity(configs.len());
    for (_, doc) in configs {
        let glb = fsh_io::write_glb(&crate::export::raw_scene(doc)?)?;
        let k = match models.iter().position(|m| *m == glb) {
            Some(k) => k,
            None => {
                models.push(glb);
                models.len() - 1
            }
        };
        model.push(k);
    }
    Ok(Product {
        models,
        model,
        variant: vec![None; configs.len()],
        hidden: vec![Vec::new(); configs.len()],
        variants: Vec::new(),
        with_variants: false,
        warnings: Vec::new(),
    })
}

/// The product for every configuration (name and configured document, in list order).
pub(super) fn product(st: &mut State, configs: &[(String, Document)]) -> Result<Product> {
    match with_seams(st, configs) {
        Ok(p) => Ok(p),
        Err(e) => {
            let mut p = basic(configs)?;
            p.warnings.insert(0, format!("the GLB with material variants could not be written ({e}); each distinct configuration is a basic GLB of its own"));
            Ok(p)
        }
    }
}
