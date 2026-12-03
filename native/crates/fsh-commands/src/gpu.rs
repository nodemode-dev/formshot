#[cfg(target_arch = "wasm32")]
use crate::device::{fallback_note, DeviceInfo, Failed, PreviewRenderer};
#[cfg(target_arch = "wasm32")]
use fsh_render_cpu::EnvImage;
#[cfg(target_arch = "wasm32")]
use fsh_scene::RenderSnapshot;
#[cfg(target_arch = "wasm32")]
use std::sync::Arc;

#[cfg(not(target_arch = "wasm32"))]
mod native {
    use crate::device::{fallback_note, region_pixels, DeviceInfo, Failed, PreviewRenderer, RegionReset, REFUSED};
    use crate::error::{EngineError, Result};
    use fsh_denoise::DenoiseOptions;
    use fsh_render_cpu::{AdaptiveSettings, EnvImage, Image, PassReport, Stats};
    use fsh_render_gpu::{AdapterReport, ContextOptions, GpuContext, GpuError, GpuRenderer, LimitsReport, Refusal, Refusals, RendererOptions};
    use fsh_scene::fsh_materials::TextureSet;
    use fsh_scene::{ImageStyle, RenderCamera, RenderSnapshot};
    use std::panic::{catch_unwind, AssertUnwindSafe};
    use std::sync::atomic::AtomicBool;
    use std::sync::{Arc, OnceLock};

    const FAILED: &str = "gpu_failed";

    /// Set to `allow` to let the GPU engine render scenes it lists only feature refusals for (development). Limit
    /// refusals always fall back.
    const FEATURES_ENV: &str = "FORMSHOT_GPU_FEATURES";

    /// Development fault for checking the fallback ladder: `refuse` (every scene is refused), `open` (opening the
    /// device fails) or `pass` (the device is lost after the first pass).
    const FAULT_ENV: &str = "FORMSHOT_GPU_FAULT";

    fn fault(kind: &str) -> bool {
        std::env::var(FAULT_ENV).is_ok_and(|v| v.eq_ignore_ascii_case(kind))
    }

    fn features_allowed() -> bool {
        std::env::var(FEATURES_ENV).is_ok_and(|v| v.eq_ignore_ascii_case("allow"))
    }

    fn adapters() -> &'static [AdapterReport] {
        static LIST: OnceLock<Vec<AdapterReport>> = OnceLock::new();
        LIST.get_or_init(|| catch_unwind(|| GpuContext::adapters(&ContextOptions::default())).unwrap_or_default())
    }

    fn id_of(a: &AdapterReport) -> String {
        format!("gpu:{}", a.index)
    }

    fn report(id: &str) -> Option<&'static AdapterReport> {
        let i: usize = id.strip_prefix("gpu:")?.parse().ok()?;
        adapters().iter().find(|a| a.index == i)
    }

    fn rank(a: &AdapterReport) -> (u32, u32, u32, usize) {
        let kind = match a.device_type.as_str() {
            "DiscreteGpu" => 0,
            "IntegratedGpu" => 1,
            "VirtualGpu" => 2,
            "Other" => 3,
            _ => 4,
        };
        (kind, u32::from(a.backend == "Gl"), u32::from(!a.ray_query), a.index)
    }

    pub(crate) fn devices(failed: &Failed) -> Vec<DeviceInfo> {
        adapters()
            .iter()
            .map(|a| {
                let (id, name, kind, backend, ray_query, available, reason) = a.device_entry();
                let lost = failed.get(&id).map(|why| format!("failed earlier in this session: {why}"));
                DeviceInfo { available: available && lost.is_none(), reason: lost.or(reason), id, name, kind, backend, ray_query }
            })
            .collect()
    }

    pub(crate) fn preferred(failed: &Failed) -> Option<String> {
        adapters().iter().filter(|a| a.usable && !failed.contains_key(&id_of(a))).min_by_key(|a| rank(a)).map(id_of)
    }

    fn effective(list: Vec<Refusal>) -> Vec<Refusal> {
        if features_allowed() {
            list.into_iter().filter(|r| r.kind == fsh_render_gpu::RefusalKind::Limit).collect()
        } else {
            list
        }
    }

    fn describe(list: &[Refusal]) -> Option<String> {
        (!list.is_empty()).then(|| list.iter().map(|r| r.message.clone()).collect::<Vec<_>>().join("; "))
    }

    fn refusals(snapshot: &RenderSnapshot, limits: Option<&LimitsReport>) -> Vec<Refusal> {
        let mut list = Refusals::check(snapshot, limits).list;
        if fault("refuse") {
            list.push(Refusal {
                kind: fsh_render_gpu::RefusalKind::Feature,
                code: "forced",
                message: format!("{FAULT_ENV}=refuse makes the GPU engine refuse every scene"),
            });
        }
        effective(list)
    }

    pub(crate) fn refusal(id: &str, snapshot: &RenderSnapshot) -> Option<String> {
        describe(&refusals(snapshot, report(id).map(|r| &r.limits)))
    }

    fn refused_note(id: &str, why: &str) -> String {
        fallback_note(id, &format!("the GPU engine refuses this scene: {why}"))
    }

    pub(crate) fn open(id: &str, snapshot: Arc<RenderSnapshot>, env: Option<EnvImage>, failed: &mut Failed) -> std::result::Result<Box<dyn PreviewRenderer>, String> {
        if let Some(why) = failed.get(id) {
            return Err(fallback_note(id, &format!("it failed earlier in this session: {why}")));
        }
        let Some(rep) = report(id) else {
            return Err(fallback_note(id, "there is no such adapter"));
        };
        if !rep.usable {
            return Err(fallback_note(id, rep.reason.as_deref().unwrap_or("the adapter is not usable")));
        }
        if let Some(why) = describe(&refusals(&snapshot, Some(&rep.limits))) {
            return Err(refused_note(id, &why));
        }
        let index = rep.index;
        let made = catch_unwind(AssertUnwindSafe(|| -> std::result::Result<GpuRenderer, GpuError> {
            if fault("open") {
                return Err(GpuError::DeviceLost(format!("{FAULT_ENV}=open makes opening the device fail")));
            }
            let ctx = Arc::new(GpuContext::open_index(&ContextOptions::default(), Some(index))?);
            let mut r = pollster::block_on(GpuRenderer::with_context(ctx, Arc::clone(&snapshot), RendererOptions::default()))?;
            if env.is_some() {
                r.set_environment_image(env.clone());
            }
            r.context().check()?;
            Ok(r)
        }));
        let r = match made {
            Ok(Ok(r)) => r,
            Ok(Err(GpuError::Refused(list))) => return Err(refused_note(id, &describe(&list).unwrap_or_default())),
            Ok(Err(e)) => {
                failed.insert(id.to_string(), e.to_string());
                return Err(fallback_note(id, &e.to_string()));
            }
            Err(_) => {
                let why = "the GPU driver stopped with an internal error".to_string();
                failed.insert(id.to_string(), why.clone());
                return Err(fallback_note(id, &why));
            }
        };
        if let Some(why) = describe(&effective(r.refusals().list.clone())) {
            return Err(refused_note(id, &why));
        }
        let backend = r.context().report().backend.clone();
        Ok(Box::new(GpuPreview { r, id: id.to_string(), backend, snapshot, camera: None, style: None, env, stop: None, region: None, textures: None }))
    }

    struct GpuPreview {
        r: GpuRenderer,
        id: String,
        backend: String,
        snapshot: Arc<RenderSnapshot>,
        camera: Option<RenderCamera>,
        style: Option<ImageStyle>,
        env: Option<EnvImage>,
        stop: Option<(&'static str, String)>,
        region: Option<[f32; 4]>,
        textures: Option<TextureSet>,
    }

    fn render_error(e: GpuError) -> EngineError {
        EngineError::Render { code: FAILED, message: e.to_string() }
    }

    impl GpuPreview {
        fn guarded<T>(&mut self, f: impl FnOnce(&mut GpuRenderer) -> std::result::Result<T, GpuError>) -> Result<T> {
            if let Some((code, message)) = &self.stop {
                return Err(EngineError::Render { code, message: message.clone() });
            }
            let out = match catch_unwind(AssertUnwindSafe(|| f(&mut self.r))) {
                Ok(r) => r.map_err(render_error),
                Err(_) => Err(EngineError::Render { code: FAILED, message: "the GPU driver stopped with an internal error".into() }),
            };
            let errors = self.r.context().take_errors();
            match out {
                Ok(_) if !errors.is_empty() => Err(EngineError::Render { code: FAILED, message: errors.join("; ") }),
                other => other,
            }
        }
    }

    impl PreviewRenderer for GpuPreview {
        fn device(&self) -> &str {
            &self.id
        }

        fn backend(&self) -> &str {
            &self.backend
        }

        fn set_snapshot(&mut self, snapshot: Arc<RenderSnapshot>) -> Result<()> {
            self.snapshot = Arc::clone(&snapshot);
            self.camera = None;
            self.style = None;
            match catch_unwind(AssertUnwindSafe(|| self.r.set_snapshot(snapshot))) {
                Ok(Ok(_)) => {
                    self.stop = describe(&effective(self.r.refusals().list.clone())).map(|why| (REFUSED, why));
                }
                Ok(Err(GpuError::Refused(list))) => self.stop = Some((REFUSED, describe(&list).unwrap_or_default())),
                Ok(Err(e)) => self.stop = Some((FAILED, e.to_string())),
                Err(_) => self.stop = Some((FAILED, "the GPU driver stopped with an internal error".into())),
            }
            if self.region.is_some() {
                let _ = self.set_region(self.region);
            }
            Ok(())
        }

        fn update_region(&mut self, snapshot: &Arc<RenderSnapshot>) -> Result<RegionReset> {
            let ids = match crate::device::changed_instances(&self.snapshot, snapshot) {
                Some(ids) if self.stop.is_none() => ids,
                _ => {
                    self.set_snapshot(Arc::clone(snapshot))?;
                    return Ok(RegionReset::Full);
                }
            };
            let (fw, fh) = self.r.film_size();
            let next = Arc::clone(snapshot);
            match self.guarded(|r| r.update_region(next, &ids, crate::device::REGION_PAD)) {
                Ok(rect) => {
                    self.snapshot = Arc::clone(snapshot);
                    self.stop = describe(&effective(self.r.refusals().list.clone())).map(|why| (REFUSED, why));
                    let cleared = rect.map(|q| (q.x1 - q.x0) as u64 * (q.y1 - q.y0) as u64).unwrap_or(0);
                    Ok(RegionReset::Region { rect, cleared, total: fw as u64 * fh as u64 })
                }
                Err(_) => {
                    self.set_snapshot(Arc::clone(snapshot))?;
                    Ok(RegionReset::Full)
                }
            }
        }

        fn update_camera(&mut self, camera: &RenderCamera) {
            self.camera = Some(*camera);
            self.r.update_camera(camera);
        }

        fn update_display(&mut self, style: ImageStyle) {
            self.style = Some(style);
            self.r.update_display(style);
        }

        fn set_environment_image(&mut self, image: Option<EnvImage>) {
            self.env = image.clone();
            self.r.set_environment_image(image);
        }

        fn set_textures(&mut self, textures: Option<TextureSet>) {
            self.textures = textures.clone();
            if self.stop.as_ref().is_some_and(|(code, _)| *code == FAILED) {
                return;
            }
            match catch_unwind(AssertUnwindSafe(|| self.r.set_textures(textures))) {
                Ok(_) => self.stop = describe(&effective(self.r.refusals().list.clone())).map(|why| (REFUSED, why)),
                Err(_) => self.stop = Some((FAILED, "the GPU driver stopped with an internal error".into())),
            }
        }

        fn set_ies(&mut self, tables: Vec<std::sync::Arc<fsh_scene::lighting::IesTable>>) {
            if self.stop.as_ref().is_some_and(|(code, _)| *code == FAILED) {
                return;
            }
            match catch_unwind(AssertUnwindSafe(|| self.r.set_ies(tables))) {
                Ok(_) => self.stop = describe(&effective(self.r.refusals().list.clone())).map(|why| (REFUSED, why)),
                Err(_) => self.stop = Some((FAILED, "the GPU driver stopped with an internal error".into())),
            }
        }

        fn set_resolution_scale(&mut self, scale: f32) -> f32 {
            if self.stop.is_none() {
                let _ = self.guarded(|r| r.set_resolution_scale(scale));
            }
            self.r.resolution_scale()
        }

        fn set_adaptive(&mut self, on: bool) {
            let on = on && self.r.accumulator().bands().len() == 1;
            if self.stop.is_some() || self.r.adaptive().enabled == on {
                return;
            }
            let settings = AdaptiveSettings { enabled: on, ..AdaptiveSettings::default() };
            let _ = self.guarded(|r| r.set_adaptive(settings));
        }

        fn set_region(&mut self, rect: Option<[f32; 4]>) -> std::result::Result<(), String> {
            self.region = rect;
            let px = rect.map(|q| region_pixels(q, self.r.width(), self.r.height()));
            self.r.set_region(px);
            Ok(())
        }

        fn render_pass(&mut self, samples: u32, cancel: &AtomicBool) -> Result<PassReport> {
            if fault("pass") && self.r.stats().passes > 0 {
                return self.guarded(|_| Err(GpuError::DeviceLost(format!("{FAULT_ENV}=pass loses the device after the first pass"))));
            }
            self.guarded(|r| r.render_pass(samples, cancel))
        }

        fn develop(&mut self, denoise: Option<DenoiseOptions>) -> Result<Image> {
            if let Some(options) = denoise.filter(|o| o.strength > 0.0) {
                let routed = self.guarded(|r| {
                    let snapshot = Arc::clone(r.snapshot());
                    Ok(crate::ext::denoise::develop_routed(&snapshot, options, || {
                        let means = r.means().map_err(|e| e.to_string())?;
                        Ok(crate::ext::denoise::Film {
                            means,
                            film: r.film_size(),
                            output: (r.width(), r.height()),
                            style: *r.display_style(),
                            transparent: snapshot.environment.background == fsh_scene::BackgroundMode::Transparent,
                            upscale: r.upscale(),
                            samples: r.stats().samples,
                        })
                    }))
                })?;
                if let Some(image) = routed {
                    return Ok(image);
                }
            }
            self.guarded(|r| r.develop(denoise))
        }

        fn stats(&self) -> Stats {
            self.r.stats()
        }

        fn width(&self) -> u32 {
            self.r.width()
        }

        fn height(&self) -> u32 {
            self.r.height()
        }

        fn inputs(&self) -> Option<(Arc<RenderSnapshot>, Option<EnvImage>)> {
            if self.camera.is_none() && self.style.is_none() {
                return Some((Arc::clone(&self.snapshot), self.env.clone()));
            }
            let mut s = (*self.snapshot).clone();
            if let Some(c) = self.camera {
                s.camera = c;
            }
            if let Some(st) = self.style {
                s.image = st;
            }
            Some((Arc::new(s), self.env.clone()))
        }

        fn fallback_textures(&self) -> Option<TextureSet> {
            self.textures.clone()
        }
    }
}

#[cfg(not(target_arch = "wasm32"))]
pub(crate) use native::{devices, open, preferred, refusal};

#[cfg(target_arch = "wasm32")]
pub(crate) fn devices(_failed: &Failed) -> Vec<DeviceInfo> {
    Vec::new()
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn preferred(_failed: &Failed) -> Option<String> {
    None
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn refusal(_id: &str, _snapshot: &RenderSnapshot) -> Option<String> {
    None
}

#[cfg(target_arch = "wasm32")]
pub(crate) fn open(id: &str, _snapshot: Arc<RenderSnapshot>, _env: Option<EnvImage>, _failed: &mut Failed) -> std::result::Result<Box<dyn PreviewRenderer>, String> {
    Err(fallback_note(id, "this build has no native GPU engine"))
}
