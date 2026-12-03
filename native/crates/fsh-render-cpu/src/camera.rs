use fsh_core::sampling::concentric_disk;
use fsh_core::{Ray, Vec2, Vec3};
use fsh_scene::{Projection, RenderCamera};

use crate::spec::CameraTable;

/// Reconstruction filter, importance-sampled into the pixel jitter so the film stays a plain running mean.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum PixelFilter {
    /// Uniform over the pixel.
    Box,
    /// Triangle of the given radius in pixels.
    Tent { radius: f32 },
    /// Gaussian of the given standard deviation in pixels, truncated at three sigma.
    Gaussian { sigma: f32 },
}

impl Default for PixelFilter {
    fn default() -> Self {
        Self::Gaussian { sigma: 0.45 }
    }
}

impl PixelFilter {
    /// Offset from the pixel centre for a uniform point `u`.
    pub fn offset(&self, u: Vec2) -> Vec2 {
        match *self {
            Self::Box => Vec2::new(u.x - 0.5, u.y - 0.5),
            Self::Tent { radius } => {
                let r = radius.clamp(0.0, 4.0);
                Vec2::new(tent(u.x) * r, tent(u.y) * r)
            }
            Self::Gaussian { sigma } => {
                let s = sigma.clamp(0.0, 2.0);
                let r = (-2.0 * (1.0 - u.x).max(1.0e-12).ln()).sqrt().min(3.0);
                let phi = 2.0 * fsh_core::math::PI * u.y;
                Vec2::new(r * phi.cos() * s, r * phi.sin() * s)
            }
        }
    }
}

fn tent(u: f32) -> f32 {
    if u < 0.5 {
        -1.0 + (2.0 * u).sqrt()
    } else {
        1.0 - (2.0 - 2.0 * u).max(0.0).sqrt()
    }
}

/// Camera ray generator for a given image size.
#[derive(Clone, Copy, Debug)]
pub(crate) struct CameraModel {
    cam: RenderCamera,
    tan_x: f32,
    tan_y: f32,
    half_w: f32,
    half_h: f32,
    width: f32,
    height: f32,
}

impl CameraModel {
    pub(crate) fn new(cam: &RenderCamera, width: u32, height: u32) -> Self {
        Self::with_aspect(cam, width, height, width.max(1) as f32 / height.max(1) as f32)
    }

    /// Film of `width` x `height` pixels framing the picture aspect `aspect` (the output's, when the film is scaled).
    pub(crate) fn with_aspect(cam: &RenderCamera, width: u32, height: u32, aspect: f32) -> Self {
        let f = cam.focal_length.max(1.0e-5);
        let tan_x = (cam.sensor_width.max(1.0e-5) / (2.0 * f)).min(1.0e4);
        let tan_y = tan_x / aspect;
        let half_h = cam.ortho_height.max(1.0e-6) * 0.5;
        Self { cam: *cam, tan_x, tan_y, half_w: half_h * aspect, half_h, width: width.max(1) as f32, height: height.max(1) as f32 }
    }

    pub(crate) fn camera(&self) -> &RenderCamera {
        &self.cam
    }

    pub(crate) fn export(&self) -> CameraTable {
        let c = &self.cam;
        let a = |v: Vec3| [v.x, v.y, v.z];
        CameraTable {
            position: a(c.position),
            right: a(c.right),
            up: a(c.up),
            forward: a(c.forward),
            orthographic: c.projection == Projection::Orthographic,
            tan_x: self.tan_x,
            tan_y: self.tan_y,
            half_w: self.half_w,
            half_h: self.half_h,
            film_width: self.width,
            film_height: self.height,
            aperture_radius: c.aperture_radius,
            focus_distance: c.focus_distance,
        }
    }

    /// Ray cone of one film pixel (Akenine-Moller et al., Ray Tracing Gems ch. 20): (width at the ray origin, spread
    /// angle). Perspective: width 0, spread `atan(2 tan_y / film height)`; orthographic: width `2 half_h / film
    /// height`, spread 0. The lens is ignored.
    pub(crate) fn pixel_cone(&self) -> (f32, f32) {
        match self.cam.projection {
            Projection::Orthographic => (2.0 * self.half_h / self.height, 0.0),
            Projection::Perspective => (0.0, (2.0 * self.tan_y / self.height).atan()),
        }
    }

    /// Ray through film position (`fx`, `fy`) in pixels from the top-left corner, with a lens sample.
    pub(crate) fn ray(&self, fx: f32, fy: f32, lens: Vec2) -> Ray {
        let sx = 2.0 * fx / self.width - 1.0;
        let sy = 1.0 - 2.0 * fy / self.height;
        let c = &self.cam;
        match c.projection {
            Projection::Orthographic => {
                let o = c.position + c.right * (sx * self.half_w) + c.up * (sy * self.half_h);
                Ray::new(o, c.forward)
            }
            Projection::Perspective => {
                let d = Vec3::new(sx * self.tan_x, sy * self.tan_y, -1.0);
                if c.aperture_radius > 0.0 {
                    let l = concentric_disk(lens) * c.aperture_radius;
                    let focus = d * c.focus_distance.max(1.0e-4);
                    let lp = Vec3::new(l.x, l.y, 0.0);
                    let dir = (focus - lp).normalize();
                    let o = c.position + c.right * lp.x + c.up * lp.y;
                    let w = (c.right * dir.x + c.up * dir.y - c.forward * dir.z).normalize();
                    Ray::new(o, w)
                } else {
                    let dn = d.normalize();
                    let w = (c.right * dn.x + c.up * dn.y - c.forward * dn.z).normalize();
                    Ray::new(c.position, w)
                }
            }
        }
    }
}
