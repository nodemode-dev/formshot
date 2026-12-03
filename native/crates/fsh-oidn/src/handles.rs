use crate::error::{OidnError, Result};
use crate::ffi::{cname, owned, Api, BufferHandle, DeviceHandle, FilterHandle, FORMAT_FLOAT3};
use std::ffi::{c_char, c_int};
use std::ptr;

/// A committed logical device; released on drop.
pub(crate) struct Device {
    pub api: &'static Api,
    raw: DeviceHandle,
}

// SAFETY: OIDN devices may be used from any thread; FormShot also only reaches one through a mutex.
unsafe impl Send for Device {}

fn thread_error(api: &Api) -> Result<()> {
    let mut msg: *const c_char = ptr::null();
    // SAFETY: a null device asks for the calling thread's last error, as oidn.h documents.
    let code = unsafe { (api.get_device_error)(ptr::null_mut(), &mut msg) };
    if code == 0 {
        Ok(())
    } else {
        Err(OidnError::library(code, owned(msg)))
    }
}

impl Device {
    /// Makes and commits a device: the CPU when `id` is `None`, else the physical device with that id.
    pub fn new(api: &'static Api, id: Option<i32>) -> Result<Device> {
        // SAFETY: plain C calls on the bound API; a null answer is checked below.
        let raw = unsafe {
            match id {
                None => (api.new_device)(crate::ffi::DEVICE_CPU),
                Some(i) => (api.new_device_by_id)(i as c_int),
            }
        };
        if raw.is_null() {
            thread_error(api)?;
            return Err(OidnError::library(1, "no device was created"));
        }
        let dev = Device { api, raw };
        dev.check()?;
        // SAFETY: `raw` is a live device.
        unsafe { (api.commit_device)(raw) };
        dev.check()?;
        Ok(dev)
    }

    /// The device's pending error, if any, as an `OidnError`.
    pub fn check(&self) -> Result<()> {
        let mut msg: *const c_char = ptr::null();
        // SAFETY: `raw` is a live device and `msg` a valid out pointer.
        let code = unsafe { (self.api.get_device_error)(self.raw, &mut msg) };
        if code == 0 {
            Ok(())
        } else {
            Err(OidnError::library(code, owned(msg)))
        }
    }

    /// An integer device parameter.
    pub fn int(&self, name: &'static str) -> i32 {
        let n = cname(name);
        // SAFETY: live device, NUL-terminated name.
        unsafe { (self.api.get_device_int)(self.raw, n.as_ptr().cast()) }
    }

    /// A buffer of `floats` f32 values.
    pub fn buffer(&self, floats: usize) -> Result<Buffer> {
        let bytes = floats.checked_mul(4).ok_or_else(|| OidnError::Input("the picture is too large".into()))?;
        // SAFETY: live device.
        let raw = unsafe { (self.api.new_buffer)(self.raw, bytes) };
        self.check()?;
        if raw.is_null() {
            return Err(OidnError::library(4, "no buffer was created"));
        }
        Ok(Buffer { api: self.api, raw, bytes })
    }

    /// A filter of `kind` ("RT").
    pub fn filter(&self, kind: &'static str) -> Result<Filter> {
        let n = cname(kind);
        // SAFETY: live device, NUL-terminated name.
        let raw = unsafe { (self.api.new_filter)(self.raw, n.as_ptr().cast()) };
        self.check()?;
        if raw.is_null() {
            return Err(OidnError::library(1, "no filter was created"));
        }
        Ok(Filter { api: self.api, raw })
    }
}

impl Drop for Device {
    fn drop(&mut self) {
        // SAFETY: the device is live and released once.
        unsafe { (self.api.release_device)(self.raw) };
    }
}

/// A device buffer; released on drop (it must go before its device, which the owners ensure by field order).
pub(crate) struct Buffer {
    api: &'static Api,
    raw: BufferHandle,
    bytes: usize,
}

// SAFETY: see `Device`.
unsafe impl Send for Buffer {}

impl Buffer {
    /// Copies `data` (at most the buffer's size) into the buffer.
    pub fn write(&self, data: &[f32]) {
        let n = (data.len() * 4).min(self.bytes);
        // SAFETY: live buffer, `n` bytes readable from `data`.
        unsafe { (self.api.write_buffer)(self.raw, 0, n, data.as_ptr().cast()) };
    }

    /// Copies the buffer into `out` (at most its size).
    pub fn read(&self, out: &mut [f32]) {
        let n = (out.len() * 4).min(self.bytes);
        // SAFETY: live buffer, `n` bytes writable in `out`.
        unsafe { (self.api.read_buffer)(self.raw, 0, n, out.as_mut_ptr().cast()) };
    }
}

impl Drop for Buffer {
    fn drop(&mut self) {
        // SAFETY: live buffer released once.
        unsafe { (self.api.release_buffer)(self.raw) };
    }
}

/// A filter; released on drop.
pub(crate) struct Filter {
    api: &'static Api,
    raw: FilterHandle,
}

// SAFETY: see `Device`.
unsafe impl Send for Filter {}

impl Filter {
    /// Binds `buffer` as the packed float3 image `name` of `width` x `height`.
    pub fn image(&self, name: &'static str, buffer: &Buffer, width: u32, height: u32) {
        let n = cname(name);
        // SAFETY: live filter and buffer; 0 strides mean packed.
        unsafe { (self.api.set_filter_image)(self.raw, n.as_ptr().cast(), buffer.raw, FORMAT_FLOAT3, width as usize, height as usize, 0, 0, 0) };
    }

    /// Sets a boolean parameter.
    pub fn set_bool(&self, name: &'static str, value: bool) {
        let n = cname(name);
        // SAFETY: live filter, NUL-terminated name.
        unsafe { (self.api.set_filter_bool)(self.raw, n.as_ptr().cast(), value) };
    }

    /// Sets an integer parameter.
    pub fn set_int(&self, name: &'static str, value: i32) {
        let n = cname(name);
        // SAFETY: live filter, NUL-terminated name.
        unsafe { (self.api.set_filter_int)(self.raw, n.as_ptr().cast(), value as c_int) };
    }

    /// Commits the parameters (the expensive step that the cache pays once per size).
    pub fn commit(&self) {
        // SAFETY: live filter.
        unsafe { (self.api.commit_filter)(self.raw) };
    }

    /// Runs the filter and waits for it.
    pub fn execute(&self) {
        // SAFETY: live filter.
        unsafe { (self.api.execute_filter)(self.raw) };
    }
}

impl Drop for Filter {
    fn drop(&mut self) {
        // SAFETY: live filter released once.
        unsafe { (self.api.release_filter)(self.raw) };
    }
}
