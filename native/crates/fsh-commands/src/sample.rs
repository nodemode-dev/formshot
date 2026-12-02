use crate::error::{EngineError, Result};
use fsh_core::{Rgb, Transform, Vec3};
use fsh_scene::{Document, Editor, Trs};
use serde_json::{json, Value};

/// Template ids `file.new` accepts, with the scene each builds.
pub const TEMPLATES: &[(&str, &str)] = &[
    ("empty-studio", "Empty studio: the built-in studio sweep and nothing else"),
    ("empty", "Same as empty-studio"),
    ("product-white", "A stand-in product (bottle and cap) on a white background under the studio"),
    ("studio-light", "Same as product-white"),
    ("studio-dark", "The stand-in product on a dark background with a strong key light"),
    ("dark-studio", "Same as studio-dark"),
    ("spheres", "Four material spheres (plastic, gold, glass, coated paint) in the studio"),
    ("turntable", "The stand-in product on a round plinth, framed for a turntable"),
    ("daylight", "The demo objects under the procedural sky and sun"),
    ("sample", "The demo scene: cube, spheres and a cylinder in four materials, studio light and an area light"),
];

struct Builder {
    ed: Editor,
}

fn hex(h: &str) -> Value {
    let c = Rgb::from_srgb_hex(h).unwrap_or(Rgb::new(0.8, 0.8, 0.8));
    json!([c.r, c.g, c.b])
}

fn trs_at(x: f32, y: f32, z: f32) -> Value {
    json!({"translation": [x, y, z]})
}

impl Builder {
    fn new(title: &str) -> Result<Self> {
        let mut ed = Editor::new(Document::new());
        ed.dispatch("document.set_info", json!({"values": {"name": title}}))?;
        Ok(Self { ed })
    }

    fn run(&mut self, name: &str, args: Value) -> Result<Vec<u64>> {
        Ok(self.ed.dispatch(name, args)?.created)
    }

    fn material(&mut self, name: &str, type_id: &str, params: Value) -> Result<u64> {
        let created = self.run("material.create", json!({"material": {"name": name, "type_id": type_id, "params": params}}))?;
        created.first().copied().ok_or_else(|| EngineError::state("material.create returned no key"))
    }

    fn prim(&mut self, name: &str, primitive: Value, transform: Value, material: u64) -> Result<u64> {
        let created = self.run(
            "scene.add_primitive",
            json!({"name": name, "primitive": primitive, "transform": transform, "material": material}),
        )?;
        created.first().copied().ok_or_else(|| EngineError::state("scene.add_primitive returned no id"))
    }

    fn area_light(&mut self, name: &str, eye: Vec3, target: Vec3, w: f32, h: f32, lumen: f32) -> Result<()> {
        let t = Transform::look_at(eye, target, Vec3::Y)?;
        let trs = Trs::from_matrix(&t.m)?;
        let trs = serde_json::to_value(trs).map_err(|e| EngineError::state(e.to_string()))?;
        self.run(
            "scene.add_light",
            json!({"name": name, "transform": trs, "light": {
                "shape": {"kind": "area_rect", "width": w, "height": h},
                "power": lumen, "unit": "lumen", "colour": {"mode": "kelvin", "kelvin": 5600.0}
            }}),
        )?;
        Ok(())
    }

    fn camera(&mut self, position: [f32; 3], target: [f32; 3], focal: f32) -> Result<()> {
        self.run(
            "camera.set",
            json!({"index": 0, "values": {"position": position, "target": target, "up": [0.0, 1.0, 0.0], "focal_length_mm": focal}}),
        )?;
        Ok(())
    }

    fn env(&mut self, values: Value) -> Result<()> {
        self.run("environment.set", json!({"values": values}))?;
        Ok(())
    }

    fn ground(&mut self, values: Value) -> Result<()> {
        self.run("ground.set", json!({"values": values}))?;
        Ok(())
    }

    fn style(&mut self, values: Value) -> Result<()> {
        self.run("image.set_style", json!({"values": values}))?;
        Ok(())
    }

    fn finish(self) -> Document {
        self.ed.into_document()
    }

    fn product(&mut self, y: f32) -> Result<()> {
        let body = self.material("Satin white", "plastic", json!({"base_color": hex("#e8e4dc"), "specular_roughness": 0.35}))?;
        let cap = self.material("Brushed aluminium", "metal", json!({"base_color": hex("#c9ccd1"), "base_metalness": 1.0, "specular_roughness": 0.28}))?;
        let label = self.material("Teal coat", "paint", json!({"base_color": hex("#1d6f73"), "specular_roughness": 0.45, "coat_weight": 1.0, "coat_roughness": 0.05}))?;
        let group = self.run("scene.add_group", json!({"name": "Product", "transform": trs_at(0.0, y, 0.0)}))?;
        let parent = group.first().copied().unwrap_or(0);
        for (name, prim, t, m) in [
            ("Body", json!({"kind": "cylinder", "radius": 0.16, "height": 0.42, "segments": 96}), trs_at(0.0, 0.21, 0.0), body),
            ("Band", json!({"kind": "cylinder", "radius": 0.162, "height": 0.12, "segments": 96}), trs_at(0.0, 0.2, 0.0), label),
            ("Shoulder", json!({"kind": "sphere", "radius": 0.16, "segments": 96, "rings": 48}), json!({"translation": [0.0, 0.42, 0.0], "scale": [1.0, 0.45, 1.0]}), body),
            ("Cap", json!({"kind": "cylinder", "radius": 0.07, "height": 0.1, "segments": 64}), trs_at(0.0, 0.53, 0.0), cap),
        ] {
            self.run("scene.add_primitive", json!({"name": name, "primitive": prim, "transform": t, "material": m, "parent": parent}))?;
        }
        Ok(())
    }

    fn demo_objects(&mut self) -> Result<()> {
        let red = self.material("Red plastic", "plastic", json!({"base_color": hex("#b3261e"), "specular_roughness": 0.3}))?;
        let gold = self.material("Gold", "metal", json!({"base_color": hex("#e6b04a"), "base_metalness": 1.0, "specular_roughness": 0.18}))?;
        let glass = self.material("Clear glass", "glass", json!({"transmission_weight": 1.0, "specular_roughness": 0.0, "specular_ior": 1.5}))?;
        let blue = self.material("Blue paint", "paint", json!({"base_color": hex("#2b4c9b"), "specular_roughness": 0.5, "coat_weight": 1.0, "coat_roughness": 0.03}))?;
        let rot = fsh_core::Quat::from_axis_angle(Vec3::Y, -0.2);
        self.prim("Cube", json!({"kind": "cube", "size": 0.5}), json!({"translation": [-0.75, 0.25, -0.15], "rotation": [rot.x, rot.y, rot.z, rot.w]}), red)?;
        self.prim("Gold sphere", json!({"kind": "sphere", "radius": 0.3, "segments": 96, "rings": 48}), trs_at(0.0, 0.3, 0.25), gold)?;
        self.prim("Glass sphere", json!({"kind": "sphere", "radius": 0.22, "segments": 96, "rings": 48}), trs_at(0.62, 0.22, 0.45), glass)?;
        self.prim("Cylinder", json!({"kind": "cylinder", "radius": 0.2, "height": 0.6, "segments": 96}), trs_at(0.7, 0.3, -0.45), blue)?;
        Ok(())
    }

    fn spheres(&mut self) -> Result<()> {
        let mats = [
            self.material("Red plastic", "plastic", json!({"base_color": hex("#b3261e"), "specular_roughness": 0.3}))?,
            self.material("Gold", "metal", json!({"base_color": hex("#e6b04a"), "base_metalness": 1.0, "specular_roughness": 0.18}))?,
            self.material("Clear glass", "glass", json!({"transmission_weight": 1.0, "specular_roughness": 0.0}))?,
            self.material("Blue paint", "paint", json!({"base_color": hex("#2b4c9b"), "specular_roughness": 0.5, "coat_weight": 1.0, "coat_roughness": 0.03}))?,
        ];
        for (i, m) in mats.iter().enumerate() {
            let x = -1.05 + 0.7 * i as f32;
            self.prim(&format!("Sphere {}", i + 1), json!({"kind": "sphere", "radius": 0.3, "segments": 96, "rings": 48}), trs_at(x, 0.3, 0.0), *m)?;
        }
        Ok(())
    }
}

/// Builds the document for a template id (see `TEMPLATES`); `None` gives the empty studio.
pub fn build(template: Option<&str>, title: &str) -> Result<Document> {
    let id = template.unwrap_or("empty-studio");
    let mut b = Builder::new(title)?;
    let studio = json!({"source": {"kind": "studio"}, "background": "environment"});
    match id {
        "empty-studio" | "empty" | "" => {
            b.env(studio)?;
            b.camera([2.4, 1.4, 3.2], [0.0, 0.4, 0.0], 50.0)?;
        }
        "product-white" | "studio-light" => {
            b.env(json!({"source": {"kind": "studio"}, "background": "colour", "background_colour": hex("#f4f4f2")}))?;
            b.product(0.0)?;
            b.area_light("Key", Vec3::new(1.4, 1.6, 1.2), Vec3::new(0.0, 0.3, 0.0), 1.0, 0.7, 1400.0)?;
            b.camera([1.1, 0.75, 1.55], [0.0, 0.3, 0.0], 60.0)?;
        }
        "studio-dark" | "dark-studio" => {
            b.env(json!({"source": {"kind": "studio"}, "brightness": 0.3, "background": "colour", "background_colour": hex("#16171a")}))?;
            b.product(0.0)?;
            b.area_light("Key", Vec3::new(-1.3, 1.4, 1.0), Vec3::new(0.0, 0.3, 0.0), 0.8, 1.2, 2200.0)?;
            b.area_light("Rim", Vec3::new(1.2, 1.0, -1.3), Vec3::new(0.0, 0.35, 0.0), 0.3, 1.2, 1200.0)?;
            b.ground(json!({"reflection": 0.25, "roughness": 0.2}))?;
            b.style(json!({"tone_map": "agx"}))?;
            b.camera([1.1, 0.7, 1.55], [0.0, 0.3, 0.0], 60.0)?;
        }
        "spheres" => {
            b.env(studio)?;
            b.spheres()?;
            b.area_light("Softbox", Vec3::new(1.5, 2.0, 1.5), Vec3::new(0.0, 0.3, 0.0), 1.2, 0.8, 1800.0)?;
            b.ground(json!({"reflection": 0.15, "roughness": 0.15}))?;
            b.camera([0.0, 1.0, 3.6], [0.0, 0.3, 0.0], 45.0)?;
        }
        "turntable" => {
            b.env(studio)?;
            let plinth = b.material("Plinth", "plastic", json!({"base_color": hex("#9a9a96"), "specular_roughness": 0.6}))?;
            b.prim("Plinth", json!({"kind": "cylinder", "radius": 0.45, "height": 0.06, "segments": 128}), trs_at(0.0, 0.03, 0.0), plinth)?;
            b.product(0.06)?;
            b.area_light("Key", Vec3::new(1.4, 1.6, 1.2), Vec3::new(0.0, 0.3, 0.0), 1.0, 0.7, 1400.0)?;
            b.camera([0.0, 0.85, 2.1], [0.0, 0.3, 0.0], 55.0)?;
        }
        "daylight" => {
            b.env(json!({"source": {"kind": "sky"}, "background": "environment"}))?;
            b.demo_objects()?;
            b.style(json!({"tone_map": "agx"}))?;
            b.camera([2.2, 1.3, 3.0], [0.0, 0.3, 0.0], 45.0)?;
        }
        "sample" => {
            b.env(studio)?;
            b.demo_objects()?;
            b.area_light("Softbox", Vec3::new(1.6, 2.1, 1.4), Vec3::new(0.0, 0.3, 0.0), 1.2, 0.8, 1800.0)?;
            b.ground(json!({"reflection": 0.15, "roughness": 0.15}))?;
            b.camera([1.9, 1.25, 2.9], [0.0, 0.3, 0.0], 45.0)?;
        }
        other => {
            let known: Vec<&str> = TEMPLATES.iter().map(|t| t.0).collect();
            return Err(EngineError::args(format!("unknown template \"{other}\" (known: {})", known.join(", "))));
        }
    }
    Ok(b.finish())
}
