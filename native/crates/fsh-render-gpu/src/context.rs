use std::sync::{Arc, Mutex};

use crate::error::{GpuError, Result};
use crate::layout::{HW_BIND_GROUPS, MIN_STORAGE_BUFFERS, MIN_UNIFORM_BINDING, WORKGROUP_X, WORKGROUP_Y};
use crate::traversal::{Traversal, TraversalMode, TRAVERSAL_ENV};

/// How to choose and open an adapter.
#[derive(Clone, Debug)]
pub struct ContextOptions {
    /// Accept a software (CPU) adapter when nothing better works.
    pub allow_software: bool,
    /// Request hardware ray queries when the adapter offers them.
    pub ray_query: bool,
    /// Prefer the first usable adapter whose name contains this text (case ignored).
    pub prefer: Option<String>,
    /// Backends to search; `None` reads `WGPU_BACKEND` and otherwise searches all.
    pub backends: Option<wgpu::Backends>,
}

impl Default for ContextOptions {
    fn default() -> Self {
        Self { allow_software: true, ray_query: true, prefer: None, backends: None }
    }
}

/// The limits that decide what the GPU engine can do on an adapter.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct LimitsReport {
    /// Storage buffers one compute stage may bind.
    pub max_storage_buffers_per_shader_stage: u32,
    /// Largest storage buffer binding, in bytes.
    pub max_storage_buffer_binding_size: u64,
    /// Largest uniform buffer binding, in bytes.
    pub max_uniform_buffer_binding_size: u64,
    /// Largest buffer, in bytes.
    pub max_buffer_size: u64,
    /// Bind groups a pipeline may use.
    pub max_bind_groups: u32,
    /// Invocations in one workgroup.
    pub max_compute_invocations_per_workgroup: u32,
    /// Workgroups along one dispatch dimension.
    pub max_compute_workgroups_per_dimension: u32,
    /// Required alignment of storage buffer binding offsets.
    pub min_storage_buffer_offset_alignment: u32,
    /// Required alignment of uniform buffer binding offsets.
    pub min_uniform_buffer_offset_alignment: u32,
}

impl From<&wgpu::Limits> for LimitsReport {
    fn from(l: &wgpu::Limits) -> Self {
        Self {
            max_storage_buffers_per_shader_stage: l.max_storage_buffers_per_shader_stage,
            max_storage_buffer_binding_size: l.max_storage_buffer_binding_size,
            max_uniform_buffer_binding_size: l.max_uniform_buffer_binding_size,
            max_buffer_size: l.max_buffer_size,
            max_bind_groups: l.max_bind_groups,
            max_compute_invocations_per_workgroup: l.max_compute_invocations_per_workgroup,
            max_compute_workgroups_per_dimension: l.max_compute_workgroups_per_dimension,
            min_storage_buffer_offset_alignment: l.min_storage_buffer_offset_alignment,
            min_uniform_buffer_offset_alignment: l.min_uniform_buffer_offset_alignment,
        }
    }
}

/// What one adapter is and whether the GPU engine will use it.
#[derive(Clone, Debug, PartialEq)]
pub struct AdapterReport {
    /// Position in the enumeration.
    pub index: usize,
    /// Adapter name.
    pub name: String,
    /// Backend (`Vulkan`, `Metal`, `Dx12`, `Gl`, `BrowserWebGpu`).
    pub backend: String,
    /// `DiscreteGpu`, `IntegratedGpu`, `VirtualGpu`, `Cpu` or `Other`.
    pub device_type: String,
    /// Driver name.
    pub driver: String,
    /// Driver version text.
    pub driver_info: String,
    /// PCI vendor id (0 when unknown).
    pub vendor: u32,
    /// PCI device id (0 when unknown).
    pub device: u32,
    /// The adapter offers experimental ray queries.
    pub ray_query: bool,
    /// The adapter offers a driver pipeline cache.
    pub pipeline_cache: bool,
    /// Limits.
    pub limits: LimitsReport,
    /// The engine can run here.
    pub usable: bool,
    /// Why not, when `usable` is false.
    pub reason: Option<String>,
    /// The traversal an automatic renderer starts with here (`FORMSHOT_GPU_TRAVERSAL` applied); a scene whose
    /// acceleration structures fail still falls back to software, as the renderer's own report then says.
    pub traversal: Traversal,
    /// Why that traversal.
    pub traversal_reason: String,
}

fn adapter_traversal(ray_query: bool, l: &wgpu::Limits) -> (Traversal, String) {
    if cfg!(target_arch = "wasm32") {
        return (Traversal::Software, "WebGPU offers no ray queries".into());
    }
    let (mode, _, note) = TraversalMode::resolve(TraversalMode::Auto);
    let fits = l.max_bind_groups >= HW_BIND_GROUPS && l.max_acceleration_structures_per_shader_stage >= 1;
    let (t, why) = match mode {
        TraversalMode::Software => (Traversal::Software, format!("software traversal asked for by {TRAVERSAL_ENV}")),
        _ if ray_query && fits => (Traversal::Hardware, "the adapter offers ray queries".to_string()),
        TraversalMode::Hardware => {
            (Traversal::Software, format!("hardware traversal asked for by {TRAVERSAL_ENV}, but the adapter cannot run it"))
        }
        TraversalMode::Auto if !ray_query => (Traversal::Software, "the adapter offers no ray queries".to_string()),
        TraversalMode::Auto => (Traversal::Software, "the adapter cannot bind an acceleration structure for the hardware kernel".to_string()),
    };
    match note {
        Some(n) => (t, format!("{why}; {n}")),
        None => (t, why),
    }
}

impl AdapterReport {
    fn new(index: usize, adapter: &wgpu::Adapter) -> Self {
        let info = adapter.get_info();
        let features = adapter.features();
        let limits = adapter.limits();
        let reason = refusal(adapter, &limits);
        let ray_query = features.contains(wgpu::Features::EXPERIMENTAL_RAY_QUERY);
        let (traversal, traversal_reason) = adapter_traversal(ray_query, &limits);
        Self {
            index,
            name: info.name.clone(),
            backend: format!("{:?}", info.backend),
            device_type: format!("{:?}", info.device_type),
            driver: info.driver.clone(),
            driver_info: info.driver_info.clone(),
            vendor: info.vendor,
            device: info.device,
            ray_query,
            pipeline_cache: features.contains(wgpu::Features::PIPELINE_CACHE),
            limits: LimitsReport::from(&limits),
            usable: reason.is_none(),
            reason,
            traversal,
            traversal_reason,
        }
    }

    /// The `render.devices` entry: (`id` = "gpu:<index>", name, kind "gpu", backend, ray_query, available, reason).
    pub fn device_entry(&self) -> (String, String, &'static str, String, bool, bool, Option<String>) {
        let name = if self.is_software() { format!("{} (software)", self.name) } else { self.name.clone() };
        (format!("gpu:{}", self.index), name, "gpu", self.backend.clone(), self.ray_query, self.usable, self.reason.clone())
    }

    /// True for a CPU (software) adapter.
    pub fn is_software(&self) -> bool {
        self.device_type == "Cpu"
    }

    #[cfg(not(target_arch = "wasm32"))]
    fn rank(&self) -> (u32, u32, u32) {
        let kind = match self.device_type.as_str() {
            "DiscreteGpu" => 0,
            "IntegratedGpu" => 1,
            "VirtualGpu" => 2,
            "Other" => 3,
            _ => 4,
        };
        let backend = if self.backend == "Gl" { 1 } else { 0 };
        (kind, backend, if self.ray_query { 0 } else { 1 })
    }
}

fn refusal(adapter: &wgpu::Adapter, l: &wgpu::Limits) -> Option<String> {
    let down = adapter.get_downlevel_capabilities();
    if !down.flags.contains(wgpu::DownlevelFlags::COMPUTE_SHADERS) {
        return Some("no compute shaders".into());
    }
    if l.max_storage_buffers_per_shader_stage < MIN_STORAGE_BUFFERS {
        return Some(format!("{} storage buffers per stage, {} needed", l.max_storage_buffers_per_shader_stage, MIN_STORAGE_BUFFERS));
    }
    if l.max_bind_groups < 2 {
        return Some(format!("{} bind groups, 2 needed", l.max_bind_groups));
    }
    if l.max_uniform_buffer_binding_size < MIN_UNIFORM_BINDING {
        return Some(format!("uniform bindings of {} bytes, {} needed", l.max_uniform_buffer_binding_size, MIN_UNIFORM_BINDING));
    }
    if l.max_compute_invocations_per_workgroup < WORKGROUP_X * WORKGROUP_Y
        || l.max_compute_workgroup_size_x < WORKGROUP_X
        || l.max_compute_workgroup_size_y < WORKGROUP_Y
    {
        return Some(format!("workgroups smaller than {WORKGROUP_X} by {WORKGROUP_Y}"));
    }
    None
}

/// Device-lost and uncaptured-error state shared with wgpu's callbacks.
#[derive(Clone, Default)]
pub(crate) struct Health {
    lost: Arc<Mutex<Option<String>>>,
    errors: Arc<Mutex<Vec<String>>>,
}

impl Health {
    fn attach(&self, device: &wgpu::Device) {
        let lost = self.lost.clone();
        device.set_device_lost_callback(move |reason, message| {
            if let Ok(mut l) = lost.lock() {
                l.get_or_insert(format!("{reason:?}: {message}"));
            }
        });
        let errors = self.errors.clone();
        device.on_uncaptured_error(Arc::new(move |e| {
            if let Ok(mut v) = errors.lock() {
                if v.len() < 64 {
                    v.push(e.to_string());
                }
            }
        }));
    }
}

/// An opened GPU device with the adapter it came from.
pub struct GpuContext {
    adapter: wgpu::Adapter,
    device: wgpu::Device,
    queue: wgpu::Queue,
    report: AdapterReport,
    ray_query: bool,
    pipeline_cache: bool,
    health: Health,
}

fn instance(opts: &ContextOptions) -> wgpu::Instance {
    let mut desc = wgpu::InstanceDescriptor::new_without_display_handle_from_env();
    if let Some(b) = opts.backends {
        desc.backends = b;
    }
    wgpu::Instance::new(desc)
}

#[cfg(not(target_arch = "wasm32"))]
fn choose(reports: &[AdapterReport], opts: &ContextOptions) -> Option<usize> {
    let mut order: Vec<&AdapterReport> =
        reports.iter().filter(|r| r.usable && (opts.allow_software || !r.is_software())).collect();
    order.sort_by_key(|r| (r.rank(), r.index));
    if let Some(p) = opts.prefer.as_ref().map(|p| p.to_lowercase()) {
        if let Some(r) = order.iter().find(|r| r.name.to_lowercase().contains(&p)) {
            return Some(r.index);
        }
    }
    order.first().map(|r| r.index)
}

#[cfg(not(target_arch = "wasm32"))]
fn refused(reports: &[AdapterReport], opts: &ContextOptions) -> Vec<String> {
    reports
        .iter()
        .map(|r| {
            let why = match &r.reason {
                Some(w) => w.clone(),
                None if r.is_software() && !opts.allow_software => "software adapter not allowed".into(),
                None => "not chosen".into(),
            };
            format!("{} ({}): {}", r.name, r.backend, why)
        })
        .collect()
}

impl GpuContext {
    /// Every adapter the instance sees, with the engine's verdict on each.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn adapters(opts: &ContextOptions) -> Vec<AdapterReport> {
        let inst = instance(opts);
        let list = pollster::block_on(inst.enumerate_adapters(opts.backends.unwrap_or(wgpu::Backends::all())));
        list.iter().enumerate().map(|(i, a)| AdapterReport::new(i, a)).collect()
    }

    /// Chooses an adapter (discrete, then integrated, then software) and opens it; blocks.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn new(opts: &ContextOptions) -> Result<Self> {
        Self::open_index(opts, None)
    }

    /// Opens the adapter `index` of `adapters()` (the `gpu:<n>` device id), or the preferred one when `None`.
    #[cfg(not(target_arch = "wasm32"))]
    pub fn open_index(opts: &ContextOptions, index: Option<usize>) -> Result<Self> {
        let inst = instance(opts);
        let list = pollster::block_on(inst.enumerate_adapters(opts.backends.unwrap_or(wgpu::Backends::all())));
        let reports: Vec<AdapterReport> = list.iter().enumerate().map(|(i, a)| AdapterReport::new(i, a)).collect();
        let pick = match index {
            Some(i) => match reports.get(i) {
                Some(r) if r.usable => Some(i),
                Some(r) => return Err(GpuError::NoAdapter(vec![format!("{} ({}): {}", r.name, r.backend, r.reason.clone().unwrap_or_default())])),
                None => return Err(GpuError::NoAdapter(vec![format!("there is no adapter gpu:{i}")])),
            },
            None => choose(&reports, opts),
        };
        let Some(k) = pick else {
            return Err(GpuError::NoAdapter(refused(&reports, opts)));
        };
        let adapter = list.into_iter().nth(k).ok_or_else(|| GpuError::NoAdapter(Vec::new()))?;
        pollster::block_on(Self::open(adapter, reports[k].clone(), opts))
    }

    /// Asks the platform for its preferred adapter and opens it (the only way on WebAssembly).
    pub async fn request(opts: &ContextOptions) -> Result<Self> {
        let inst = instance(opts);
        let adapter = inst
            .request_adapter(&wgpu::RequestAdapterOptions {
                power_preference: wgpu::PowerPreference::HighPerformance,
                force_fallback_adapter: false,
                compatible_surface: None,
                apply_limit_buckets: false,
            })
            .await
            .map_err(|e| GpuError::NoAdapter(vec![e.to_string()]))?;
        let report = AdapterReport::new(0, &adapter);
        if let Some(r) = &report.reason {
            return Err(GpuError::NoAdapter(vec![format!("{} ({}): {r}", report.name, report.backend)]));
        }
        if report.is_software() && !opts.allow_software {
            return Err(GpuError::NoAdapter(vec![format!("{} ({}): software adapter not allowed", report.name, report.backend)]));
        }
        Self::open(adapter, report, opts).await
    }

    async fn open(adapter: wgpu::Adapter, report: AdapterReport, opts: &ContextOptions) -> Result<Self> {
        let ray_query = opts.ray_query && report.ray_query;
        let pipeline_cache = report.pipeline_cache;
        let mut features = wgpu::Features::empty();
        if ray_query {
            features |= wgpu::Features::EXPERIMENTAL_RAY_QUERY;
        }
        if pipeline_cache {
            features |= wgpu::Features::PIPELINE_CACHE;
        }
        let experimental = if ray_query {
            unsafe { wgpu::ExperimentalFeatures::enabled() }
        } else {
            wgpu::ExperimentalFeatures::disabled()
        };
        let (device, queue) = adapter
            .request_device(&wgpu::DeviceDescriptor {
                label: Some("fsh-render-gpu"),
                required_features: features,
                required_limits: adapter.limits(),
                experimental_features: experimental,
                memory_hints: wgpu::MemoryHints::Performance,
                trace: wgpu::Trace::Off,
            })
            .await
            .map_err(|e| GpuError::Device(e.to_string()))?;
        let health = Health::default();
        health.attach(&device);
        Ok(Self { adapter, device, queue, report, ray_query, pipeline_cache, health })
    }

    /// The chosen adapter.
    pub fn report(&self) -> &AdapterReport {
        &self.report
    }

    /// True when the device was opened with ray queries.
    pub fn has_ray_query(&self) -> bool {
        self.ray_query
    }

    /// True when the device was opened with the driver pipeline cache.
    pub fn has_pipeline_cache(&self) -> bool {
        self.pipeline_cache
    }

    /// The device's limits.
    pub fn limits(&self) -> wgpu::Limits {
        self.device.limits()
    }

    /// Why the device was lost, once it has been.
    pub fn lost(&self) -> Option<String> {
        self.health.lost.lock().ok().and_then(|l| l.clone())
    }

    /// Fails with `DeviceLost` once the device is gone.
    pub fn check(&self) -> Result<()> {
        match self.lost() {
            Some(r) => Err(GpuError::DeviceLost(r)),
            None => Ok(()),
        }
    }

    /// Uncaptured validation and out-of-memory errors since the last call.
    pub fn take_errors(&self) -> Vec<String> {
        self.health.errors.lock().map(|mut v| std::mem::take(&mut *v)).unwrap_or_default()
    }

    /// The wgpu adapter.
    pub fn adapter(&self) -> &wgpu::Adapter {
        &self.adapter
    }

    /// The wgpu device.
    pub fn device(&self) -> &wgpu::Device {
        &self.device
    }

    /// The wgpu queue.
    pub fn queue(&self) -> &wgpu::Queue {
        &self.queue
    }
}
