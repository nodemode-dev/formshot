use crate::contract::{DenoiseInput, DenoiseOptions, Quality};
use crate::error::{OidnError, Result};
use crate::ffi::{cname, owned, Api, QUALITY_BALANCED, QUALITY_FAST, QUALITY_HIGH};
use crate::handles::{Buffer, Device, Filter};
use crate::locate::{locate, Located};
use std::sync::{Mutex, MutexGuard};
use std::time::Instant;

const MAX_SETS: usize = 3;

/// Which kind of device to denoise on.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum DevicePreference {
    /// The CPU device (the default).
    Cpu,
    /// A GPU the library reports, if one works; else the CPU.
    Gpu,
}

impl DevicePreference {
    /// Wire name.
    pub fn as_str(self) -> &'static str {
        match self {
            DevicePreference::Cpu => "cpu",
            DevicePreference::Gpu => "gpu",
        }
    }

    fn from_env() -> Self {
        match std::env::var("FORMSHOT_OIDN_DEVICE").map(|v| v.trim().to_ascii_lowercase()) {
            Ok(v) if v == "gpu" || v == "auto" => DevicePreference::Gpu,
            _ => DevicePreference::Cpu,
        }
    }
}

/// A physical device the library reports.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PhysicalDevice {
    pub id: i32,
    pub kind: &'static str,
    pub name: String,
}

/// What one denoise call did, for status lines.
#[derive(Clone, Debug, PartialEq)]
pub struct RunInfo {
    pub width: u32,
    pub height: u32,
    pub quality: Quality,
    pub albedo: bool,
    pub normal: bool,
    pub prefiltered: bool,
    pub alpha: bool,
    pub reused: bool,
    pub commit_seconds: f64,
    pub seconds: f64,
    pub device: String,
}

#[derive(Clone, Copy, PartialEq, Eq)]
struct Key {
    width: u32,
    height: u32,
    quality: i32,
    albedo: bool,
    normal: bool,
    prefilter: bool,
    alpha: bool,
}

struct FilterSet {
    key: Key,
    main: Filter,
    albedo_pre: Option<Filter>,
    normal_pre: Option<Filter>,
    colour: Buffer,
    albedo: Option<Buffer>,
    normal: Option<Buffer>,
    output: Buffer,
    used: u64,
}

struct Runtime {
    sets: Vec<FilterSet>,
    device: Device,
    device_name: String,
    version: i32,
    physical: Vec<PhysicalDevice>,
    clock: u64,
}

struct State {
    api: Option<(&'static Api, Located)>,
    runtime: Option<Runtime>,
    preference: Option<DevicePreference>,
    note: Option<String>,
    last: Option<RunInfo>,
}

static STATE: Mutex<State> = Mutex::new(State { api: None, runtime: None, preference: None, note: None, last: None });

fn state() -> MutexGuard<'static, State> {
    STATE.lock().unwrap_or_else(|e| e.into_inner())
}

pub(crate) fn guard<T>(f: impl FnOnce() -> Result<T>) -> Result<T> {
    std::panic::catch_unwind(std::panic::AssertUnwindSafe(f)).unwrap_or_else(|_| Err(OidnError::library(1, "an internal error stopped the denoiser")))
}

fn kind_name(t: i32) -> &'static str {
    match t {
        1 => "cpu",
        2 => "sycl",
        3 => "cuda",
        4 => "hip",
        5 => "metal",
        _ => "other",
    }
}

fn quality_code(q: Quality) -> i32 {
    match q {
        Quality::Fast => QUALITY_FAST,
        Quality::Balanced => QUALITY_BALANCED,
        Quality::High => QUALITY_HIGH,
    }
}

fn physical(api: &'static Api) -> Vec<PhysicalDevice> {
    let t = cname("type");
    let n = cname("name");
    // SAFETY: plain queries on the bound API.
    let count = unsafe { (api.get_num_physical_devices)() }.clamp(0, 64);
    (0..count)
        .map(|id| {
            // SAFETY: `id` is below the reported count; names are NUL-terminated.
            let kind = unsafe { (api.get_physical_device_int)(id, t.as_ptr().cast()) };
            // SAFETY: as above; the string is copied at once.
            let name = owned(unsafe { (api.get_physical_device_string)(id, n.as_ptr().cast()) });
            PhysicalDevice { id, kind: kind_name(kind), name }
        })
        .collect()
}

fn smoke(device: &Device) -> Result<()> {
    let colour = device.buffer(8 * 8 * 3)?;
    let output = device.buffer(8 * 8 * 3)?;
    colour.write(&[0.5; 8 * 8 * 3]);
    let f = device.filter("RT")?;
    f.image("color", &colour, 8, 8);
    f.image("output", &output, 8, 8);
    f.set_bool("hdr", true);
    f.commit();
    device.check()?;
    f.execute();
    device.check()?;
    let mut out = [0.0f32; 8 * 8 * 3];
    output.read(&mut out);
    if out.iter().all(|v| v.is_finite()) {
        Ok(())
    } else {
        Err(OidnError::library(1, "the device gave a picture that is not finite"))
    }
}

fn open_device(api: &'static Api, preference: DevicePreference, physical: &[PhysicalDevice]) -> Result<(Device, String, Option<String>)> {
    let mut note = None;
    if preference == DevicePreference::Gpu {
        let gpus: Vec<&PhysicalDevice> = physical.iter().filter(|p| p.kind != "cpu").collect();
        if gpus.is_empty() {
            note = Some("no GPU device is reported by Open Image Denoise; the CPU device is used".to_string());
        }
        for p in gpus {
            match Device::new(api, Some(p.id)).and_then(|d| smoke(&d).map(|_| d)) {
                Ok(d) => return Ok((d, format!("{} ({})", p.kind, p.name), None)),
                Err(e) => note = Some(format!("the {} device {} did not work ({e}); the CPU device is used", p.kind, p.name)),
            }
        }
    }
    let d = Device::new(api, None)?;
    Ok((d, "cpu".to_string(), note))
}

impl State {
    fn api(&mut self) -> Result<&'static Api> {
        if let Some((api, _)) = self.api {
            return Ok(api);
        }
        let found = locate()?;
        let api: &'static Api = Box::leak(Box::new(Api::load(&found.path)?));
        self.api = Some((api, found));
        Ok(api)
    }

    fn runtime(&mut self) -> Result<&mut Runtime> {
        if self.runtime.is_none() {
            let api = self.api()?;
            let preference = *self.preference.get_or_insert_with(DevicePreference::from_env);
            let physical = physical(api);
            let (device, device_name, note) = open_device(api, preference, &physical)?;
            let version = device.int("version");
            self.note = note;
            self.runtime = Some(Runtime { sets: Vec::new(), device, device_name, version, physical, clock: 0 });
        }
        Ok(self.runtime.as_mut().expect("runtime set above"))
    }
}

impl Runtime {
    fn set(&mut self, key: Key) -> Result<(usize, bool, f64)> {
        self.clock += 1;
        if let Some(i) = self.sets.iter().position(|s| s.key == key) {
            self.sets[i].used = self.clock;
            return Ok((i, true, 0.0));
        }
        if self.sets.len() >= MAX_SETS {
            if let Some(oldest) = self.sets.iter().enumerate().min_by_key(|(_, s)| s.used).map(|(i, _)| i) {
                self.sets.remove(oldest);
            }
        }
        let t0 = Instant::now();
        let built = build_set(&self.device, key, self.clock)?;
        self.sets.push(built);
        Ok((self.sets.len() - 1, false, t0.elapsed().as_secs_f64()))
    }
}

fn build_set(d: &Device, key: Key, clock: u64) -> Result<FilterSet> {
    let (w, h) = (key.width, key.height);
    let floats = (w as usize) * (h as usize) * 3;
    let colour = d.buffer(floats)?;
    let output = d.buffer(floats)?;
    let albedo = if key.albedo { Some(d.buffer(floats)?) } else { None };
    let normal = if key.normal { Some(d.buffer(floats)?) } else { None };
    let main = d.filter("RT")?;
    main.image("color", &colour, w, h);
    if let Some(a) = &albedo {
        main.image("albedo", a, w, h);
    }
    if let Some(n) = &normal {
        main.image("normal", n, w, h);
    }
    main.image("output", &output, w, h);
    main.set_bool("hdr", !key.alpha);
    main.set_bool("cleanAux", key.prefilter);
    main.set_int("quality", key.quality);
    main.commit();
    d.check()?;
    let prefilter = |name: &'static str, buf: &Buffer| -> Result<Filter> {
        let f = d.filter("RT")?;
        f.image(name, buf, w, h);
        f.image("output", buf, w, h);
        f.set_int("quality", key.quality);
        f.commit();
        d.check()?;
        Ok(f)
    };
    let albedo_pre = match (&albedo, key.prefilter) {
        (Some(a), true) => Some(prefilter("albedo", a)?),
        _ => None,
    };
    let normal_pre = match (&normal, key.prefilter) {
        (Some(n), true) => Some(prefilter("normal", n)?),
        _ => None,
    };
    Ok(FilterSet { key, main, albedo_pre, normal_pre, colour, albedo, normal, output, used: clock })
}

fn flatten(px: &[[f32; 3]], lo: f32, hi: f32) -> Vec<f32> {
    px.iter().flat_map(|p| p.map(|v| if v.is_finite() { v.clamp(lo, hi) } else { 0.0 })).collect()
}

fn check_input(input: &DenoiseInput) -> Result<usize> {
    let n = (input.width as usize).checked_mul(input.height as usize).ok_or_else(|| OidnError::Input("the picture is too large".into()))?;
    if n == 0 {
        return Err(OidnError::Input("the picture has no pixels".into()));
    }
    if input.colour.len() != n {
        return Err(OidnError::Input(format!("the colour has {} pixels for {}x{}", input.colour.len(), input.width, input.height)));
    }
    for (name, len) in [("albedo", input.albedo.map(<[_]>::len)), ("normal", input.normal.map(<[_]>::len))] {
        if let Some(l) = len.filter(|l| *l != n) {
            return Err(OidnError::Input(format!("the {name} guide has {l} pixels for {}x{}", input.width, input.height)));
        }
    }
    Ok(n)
}

fn execute(st: &mut State, key: Key, colour: &[f32], albedo: Option<Vec<f32>>, normal: Option<Vec<f32>>) -> Result<Vec<f32>> {
    let t0 = Instant::now();
    let rt = st.runtime()?;
    let (i, reused, commit_seconds) = rt.set(key)?;
    let result = (|| {
        let s = &rt.sets[i];
        s.colour.write(colour);
        if let (Some(b), Some(a)) = (&s.albedo, &albedo) {
            b.write(a);
        }
        if let (Some(b), Some(nm)) = (&s.normal, &normal) {
            b.write(nm);
        }
        for f in [&s.albedo_pre, &s.normal_pre].into_iter().flatten() {
            f.execute();
            rt.device.check()?;
        }
        s.main.execute();
        rt.device.check()?;
        let mut out = vec![0.0f32; colour.len()];
        s.output.read(&mut out);
        rt.device.check()?;
        Ok(out)
    })();
    if result.is_err() {
        rt.sets.remove(i);
    }
    let device = rt.device_name.clone();
    let out = result?;
    st.last = Some(RunInfo {
        width: key.width,
        height: key.height,
        quality: match key.quality {
            QUALITY_FAST => Quality::Fast,
            QUALITY_HIGH => Quality::High,
            _ => Quality::Balanced,
        },
        albedo: key.albedo,
        normal: key.normal,
        prefiltered: key.prefilter,
        alpha: key.alpha,
        reused,
        commit_seconds,
        seconds: t0.elapsed().as_secs_f64(),
        device,
    });
    Ok(out)
}

/// Denoises the scene-linear colour with Open Image Denoise's RT filter, guided by albedo and normal when given (a
/// normal is used only with an albedo); noisy guides are prefiltered first and the filter is told they are clean.
/// The result is blended with the input by `strength`. The library is loaded on the first call; filters are kept
/// per picture size, so repeated calls at one size pay the commit once.
pub fn denoise(input: &DenoiseInput, options: &DenoiseOptions) -> Result<Vec<[f32; 3]>> {
    guard(|| {
        check_input(input)?;
        let strength = if options.strength.is_finite() { options.strength.clamp(0.0, 1.0) } else { 1.0 };
        if strength <= 0.0 {
            return Ok(input.colour.to_vec());
        }
        let albedo = input.albedo.map(|a| flatten(a, 0.0, 1.0));
        let normal = if albedo.is_some() { input.normal.map(|n| flatten(n, -1.0, 1.0)) } else { None };
        let key = Key {
            width: input.width,
            height: input.height,
            quality: quality_code(options.quality),
            albedo: albedo.is_some(),
            normal: normal.is_some(),
            prefilter: input.guides_noisy && albedo.is_some(),
            alpha: false,
        };
        let colour = flatten(input.colour, 0.0, f32::MAX);
        let mut st = state();
        let out = execute(&mut st, key, &colour, albedo, normal)?;
        Ok(input
            .colour
            .iter()
            .zip(out.as_chunks::<3>().0)
            .map(|(c, d)| {
                let mut p = [0.0f32; 3];
                for k in 0..3 {
                    let v = if d[k].is_finite() { d[k].max(0.0) } else { c[k] };
                    p[k] = c[k] + (v - c[k]) * strength;
                }
                p
            })
            .collect())
    })
}

/// Denoises a coverage channel through its own RT filter without guides (as an LDR grey picture); fully opaque
/// pixels stay exactly 1, and the result is blended with the input by `strength`.
pub fn denoise_alpha(alpha: &[f32], width: u32, height: u32, options: &DenoiseOptions) -> Result<Vec<f32>> {
    guard(|| {
        let n = (width as usize).checked_mul(height as usize).ok_or_else(|| OidnError::Input("the picture is too large".into()))?;
        if n == 0 || alpha.len() != n {
            return Err(OidnError::Input(format!("the alpha has {} pixels for {width}x{height}", alpha.len())));
        }
        let strength = if options.strength.is_finite() { options.strength.clamp(0.0, 1.0) } else { 1.0 };
        if strength <= 0.0 {
            return Ok(alpha.to_vec());
        }
        let grey: Vec<f32> = alpha.iter().flat_map(|a| [if a.is_finite() { a.clamp(0.0, 1.0) } else { 0.0 }; 3]).collect();
        let key = Key { width, height, quality: quality_code(options.quality), albedo: false, normal: false, prefilter: false, alpha: true };
        let mut st = state();
        let out = execute(&mut st, key, &grey, None, None)?;
        Ok(alpha
            .iter()
            .zip(out.as_chunks::<3>().0)
            .map(|(a, d)| if *a >= 1.0 { *a } else { a + (d[0].clamp(0.0, 1.0) - a) * strength })
            .collect())
    })
}

/// Chooses the device kind for the next device made (the current one is dropped when the choice changes).
pub fn set_device_preference(preference: DevicePreference) {
    let mut st = state();
    if st.preference != Some(preference) {
        st.preference = Some(preference);
        st.runtime = None;
        st.note = None;
    }
}

/// Drops the device and every cached filter (the library stays loaded).
pub fn release() {
    let mut st = state();
    st.runtime = None;
    st.note = None;
}

/// What the last successful denoise call did.
pub fn last_run() -> Option<RunInfo> {
    state().last.clone()
}

pub(crate) struct Snapshot {
    pub located: Option<Located>,
    pub loaded: bool,
    pub version: Option<i32>,
    pub device: Option<String>,
    pub physical: Vec<PhysicalDevice>,
    pub preference: DevicePreference,
    pub note: Option<String>,
    pub filters: usize,
    pub error: Option<OidnError>,
}

pub(crate) fn snapshot(probe: bool) -> Snapshot {
    let mut st = state();
    let error = if probe { guard(|| st.runtime().map(|_| ())).err() } else { None };
    let preference = st.preference.unwrap_or_else(DevicePreference::from_env);
    let rt = st.runtime.as_ref();
    Snapshot {
        located: st.api.as_ref().map(|(_, l)| l.clone()),
        loaded: st.api.is_some(),
        version: rt.map(|r| r.version),
        device: rt.map(|r| r.device_name.clone()),
        physical: rt.map(|r| r.physical.clone()).unwrap_or_default(),
        preference,
        note: st.note.clone(),
        filters: rt.map_or(0, |r| r.sets.len()),
        error,
    }
}
