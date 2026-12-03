use crate::error::{OidnError, Result};
use libloading::Library;
use std::ffi::{c_char, c_int, c_void};
use std::path::Path;

pub(crate) type DeviceHandle = *mut c_void;
pub(crate) type FilterHandle = *mut c_void;
pub(crate) type BufferHandle = *mut c_void;

pub(crate) const DEVICE_CPU: c_int = 1;
pub(crate) const FORMAT_FLOAT3: c_int = 3;
pub(crate) const QUALITY_FAST: c_int = 4;
pub(crate) const QUALITY_BALANCED: c_int = 5;
pub(crate) const QUALITY_HIGH: c_int = 6;

/// The C functions FormShot calls, bound by hand from the loaded library, which stays loaded with them.
pub(crate) struct Api {
    pub get_num_physical_devices: unsafe extern "C" fn() -> c_int,
    pub get_physical_device_int: unsafe extern "C" fn(c_int, *const c_char) -> c_int,
    pub get_physical_device_string: unsafe extern "C" fn(c_int, *const c_char) -> *const c_char,
    pub new_device: unsafe extern "C" fn(c_int) -> DeviceHandle,
    pub new_device_by_id: unsafe extern "C" fn(c_int) -> DeviceHandle,
    pub commit_device: unsafe extern "C" fn(DeviceHandle),
    pub release_device: unsafe extern "C" fn(DeviceHandle),
    pub get_device_error: unsafe extern "C" fn(DeviceHandle, *mut *const c_char) -> c_int,
    pub get_device_int: unsafe extern "C" fn(DeviceHandle, *const c_char) -> c_int,
    pub new_buffer: unsafe extern "C" fn(DeviceHandle, usize) -> BufferHandle,
    pub write_buffer: unsafe extern "C" fn(BufferHandle, usize, usize, *const c_void),
    pub read_buffer: unsafe extern "C" fn(BufferHandle, usize, usize, *mut c_void),
    pub release_buffer: unsafe extern "C" fn(BufferHandle),
    pub new_filter: unsafe extern "C" fn(DeviceHandle, *const c_char) -> FilterHandle,
    pub set_filter_image: unsafe extern "C" fn(FilterHandle, *const c_char, BufferHandle, c_int, usize, usize, usize, usize, usize),
    pub set_filter_bool: unsafe extern "C" fn(FilterHandle, *const c_char, bool),
    pub set_filter_int: unsafe extern "C" fn(FilterHandle, *const c_char, c_int),
    pub commit_filter: unsafe extern "C" fn(FilterHandle),
    pub execute_filter: unsafe extern "C" fn(FilterHandle),
    pub release_filter: unsafe extern "C" fn(FilterHandle),
    _library: Library,
}

fn load_library(path: &Path) -> std::result::Result<Library, libloading::Error> {
    #[cfg(windows)]
    {
        const LOAD_WITH_ALTERED_SEARCH_PATH: u32 = 0x0000_0008;
        // SAFETY: loading Open Image Denoise runs its initialisers, which have no preconditions on our side.
        unsafe { libloading::os::windows::Library::load_with_flags(path, LOAD_WITH_ALTERED_SEARCH_PATH).map(Library::from) }
    }
    #[cfg(not(windows))]
    {
        // SAFETY: as above.
        unsafe { Library::new(path) }
    }
}

macro_rules! bind {
    ($lib:expr, $name:literal) => {{
        // SAFETY: the symbol is declared with the signature of OIDN 2.x's oidn.h, and the pointer is kept only beside
        // the library it came from.
        let symbol = unsafe { $lib.get(concat!($name, "\0").as_bytes()) }
            .map_err(|e| OidnError::Symbol { name: $name.to_string(), message: e.to_string() })?;
        *symbol
    }};
}

impl Api {
    /// Loads the library at `path` and binds every function, or says which one is missing.
    pub fn load(path: &Path) -> Result<Api> {
        let lib = load_library(path).map_err(|e| OidnError::Load { path: path.to_path_buf(), message: e.to_string() })?;
        Ok(Api {
            get_num_physical_devices: bind!(lib, "oidnGetNumPhysicalDevices"),
            get_physical_device_int: bind!(lib, "oidnGetPhysicalDeviceInt"),
            get_physical_device_string: bind!(lib, "oidnGetPhysicalDeviceString"),
            new_device: bind!(lib, "oidnNewDevice"),
            new_device_by_id: bind!(lib, "oidnNewDeviceByID"),
            commit_device: bind!(lib, "oidnCommitDevice"),
            release_device: bind!(lib, "oidnReleaseDevice"),
            get_device_error: bind!(lib, "oidnGetDeviceError"),
            get_device_int: bind!(lib, "oidnGetDeviceInt"),
            new_buffer: bind!(lib, "oidnNewBuffer"),
            write_buffer: bind!(lib, "oidnWriteBuffer"),
            read_buffer: bind!(lib, "oidnReadBuffer"),
            release_buffer: bind!(lib, "oidnReleaseBuffer"),
            new_filter: bind!(lib, "oidnNewFilter"),
            set_filter_image: bind!(lib, "oidnSetFilterImage"),
            set_filter_bool: bind!(lib, "oidnSetFilterBool"),
            set_filter_int: bind!(lib, "oidnSetFilterInt"),
            commit_filter: bind!(lib, "oidnCommitFilter"),
            execute_filter: bind!(lib, "oidnExecuteFilter"),
            release_filter: bind!(lib, "oidnReleaseFilter"),
            _library: lib,
        })
    }
}

/// A NUL-terminated name for the C API.
pub(crate) fn cname(name: &'static str) -> Vec<u8> {
    let mut v = Vec::with_capacity(name.len() + 1);
    v.extend_from_slice(name.as_bytes());
    v.push(0);
    v
}

/// Copies a C string the library owns into Rust, or an empty string for null.
pub(crate) fn owned(ptr: *const c_char) -> String {
    if ptr.is_null() {
        return String::new();
    }
    // SAFETY: the library hands out NUL-terminated strings valid until its next call on this thread.
    unsafe { std::ffi::CStr::from_ptr(ptr) }.to_string_lossy().into_owned()
}
