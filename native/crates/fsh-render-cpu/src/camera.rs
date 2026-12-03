use fsh_core::sampling::concentric_disk;
use fsh_core::{Ray, Vec2, Vec3};
use fsh_scene::{FisheyeCrop, Projection, RenderCamera};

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
    aspect: f32,
}

/// Point on the unit aperture for a uniform `u`: the concentric disc, or with `blades` of at least 3 a regular polygon
/// with corners on the unit circle (the first at `rotation` plus a quarter turn, so 0 puts a corner straight up),
/// uniform by area: `u.x` picks one of the `blades` equal triangles fanned from the centre and is rescaled to 0..1,
/// then `p = sqrt(a) ((1 - u.y) c_i + u.y c_(i+1))`.
pub(crate) fn aperture_point(u: Vec2, blades: u32, rotation: f32) -> Vec2 {
    if blades < 3 {
        return concentric_disk(u);
    }
    let n = blades as f32;
    let f = u.x * n;
    let i = f.floor().min(n - 1.0);
    let a = (f - i).clamp(0.0, 1.0);
    let step = fsh_core::math::TWO_PI / n;
    let p0 = rotation + fsh_core::math::HALF_PI + i * step;
    let p1 = p0 + step;
    let s = a.sqrt();
    let b = u.y;
    Vec2::new(s * ((1.0 - b) * p0.cos() + b * p1.cos()), s * ((1.0 - b) * p0.sin() + b * p1.sin()))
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
        Self {
            cam: *cam,
            tan_x,
            tan_y,
            half_w: half_h * aspect,
            half_h,
            width: width.max(1) as f32,
            height: height.max(1) as f32,
            aspect,
        }
    }

    /// Lens position in camera space for a uniform `u`: the aperture point, squeezed to `1/sqrt(k)` of its width and
    /// `sqrt(k)` of its height for an anamorphic squeeze `k` (same area), times the aperture radius.
    fn lens_point(&self, u: Vec2) -> Vec2 {
        let c = &self.cam;
        let p = aperture_point(u, c.aperture_blades, c.aperture_rotation);
        let p = if c.anamorphic_squeeze != 1.0 {
            let k = c.anamorphic_squeeze.max(1.0e-3).sqrt();
            Vec2::new(p.x / k, p.y * k)
        } else {
            p
        };
        p * c.aperture_radius
    }

    fn lens_ray(&self, d: Vec3, lens: Vec2) -> Ray {
        let c = &self.cam;
        if c.aperture_radius > 0.0 {
            let l = self.lens_point(lens);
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
            projection: c.projection,
            shift_x: c.shift_x,
            shift_y: c.shift_y,
            fisheye_mapping: c.fisheye_mapping,
            fisheye_fov: c.fisheye_fov,
            fisheye_crop: c.fisheye_crop,
            aperture_blades: c.aperture_blades,
            aperture_rotation: c.aperture_rotation,
            anamorphic_squeeze: c.anamorphic_squeeze,
            aspect: self.aspect,
        }
    }

    /// Ray cone of one film pixel (Akenine-Moller et al., Ray Tracing Gems ch. 20): (width at the ray origin, spread
    /// angle). Perspective: width 0, spread `atan(2 tan_y / film height)`; orthographic: width `2 half_h / film
    /// height`, spread 0. Shifted perspective as perspective; fisheye `fov / (edge * film height)` with `edge` 1
    /// (circular) or `sqrt(aspect^2 + 1)` (full frame); equirectangular `pi / film height`; cylindrical
    /// `2 pi / film width`. The lens is ignored.
    pub(crate) fn pixel_cone(&self) -> (f32, f32) {
        match self.cam.projection {
            Projection::Orthographic => (2.0 * self.half_h / self.height, 0.0),
            Projection::Perspective | Projection::ShiftedPerspective => (0.0, (2.0 * self.tan_y / self.height).atan()),
            Projection::Fisheye => {
                let edge = match self.cam.fisheye_crop {
                    FisheyeCrop::Circular => 1.0,
                    FisheyeCrop::FullFrame => (self.aspect * self.aspect + 1.0).sqrt(),
                };
                (0.0, self.cam.fisheye_fov / (edge * self.height))
            }
            Projection::Equirectangular => (0.0, fsh_core::math::PI / self.height),
            Projection::Cylindrical => (0.0, fsh_core::math::TWO_PI / self.width),
        }
    }

    /// True when the camera moves within the shutter.
    pub(crate) fn moves(&self) -> bool {
        !self.cam.motion.is_still()
    }

    /// `ray` at shutter time `time`: a moving camera's eye and orientation are interpolated to that time (position
    /// linearly, rotation by slerp; the lens and projection do not change), and the ray carries the time.
    pub(crate) fn ray_at(&self, fx: f32, fy: f32, lens: Vec2, time: f32) -> Option<Ray> {
        let Some(k) = self.cam.motion.at(time) else { return self.ray(fx, fy, lens).map(|r| r.at_time(time)) };
        let (right, up, forward) = k.basis();
        let mut moved = *self;
        moved.cam.position = k.position;
        moved.cam.right = right;
        moved.cam.up = up;
        moved.cam.forward = forward;
        moved.ray(fx, fy, lens).map(|r| r.at_time(time))
    }

    /// Ray through film position (`fx`, `fy`) in pixels from the top-left corner, with a lens sample; `None` where the
    /// projection sees nothing (outside a circular fisheye's image).
    pub(crate) fn ray(&self, fx: f32, fy: f32, lens: Vec2) -> Option<Ray> {
        let sx = 2.0 * fx / self.width - 1.0;
        let sy = 1.0 - 2.0 * fy / self.height;
        let c = &self.cam;
        match c.projection {
            Projection::Orthographic => {
                let o = c.position + c.right * (sx * self.half_w) + c.up * (sy * self.half_h);
                Some(Ray::new(o, c.forward))
            }
            Projection::Perspective => Some(self.lens_ray(Vec3::new(sx * self.tan_x, sy * self.tan_y, -1.0), lens)),
            Projection::ShiftedPerspective => Some(self.lens_ray(c.image_direction(sx, sy, self.aspect)?, lens)),
            Projection::Fisheye | Projection::Equirectangular | Projection::Cylindrical => {
                let dn = c.image_direction(sx, sy, self.aspect)?.normalize();
                let w = (c.right * dn.x + c.up * dn.y - c.forward * dn.z).normalize();
                Some(Ray::new(c.position, w))
            }
        }
    }
}
