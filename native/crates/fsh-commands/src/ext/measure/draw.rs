//! A small vector rasteriser for measurement overlays in final renders: anti-aliased lines with round ends, filled
//! boxes and text in the label font, blended into the scene-linear beauty before it is developed.

use super::font;
use fsh_core::Rgb;

/// Pixels of the beauty to draw into.
pub(crate) struct Canvas<'a> {
    pub width: usize,
    pub height: usize,
    pub radiance: &'a mut [Rgb],
    pub alpha: &'a mut [f32],
}

impl Canvas<'_> {
    fn blend(&mut self, x: i64, y: i64, c: Rgb, a: f32) {
        if a <= 0.0 || x < 0 || y < 0 || x >= self.width as i64 || y >= self.height as i64 {
            return;
        }
        let i = y as usize * self.width + x as usize;
        let (Some(px), Some(al)) = (self.radiance.get_mut(i), self.alpha.get_mut(i)) else { return };
        let a = a.min(1.0);
        let keep = 1.0 - a;
        *px = Rgb { r: px.r * keep + c.r * a, g: px.g * keep + c.g * a, b: px.b * keep + c.b * a };
        *al = *al + (1.0 - *al) * a;
    }

    /// A line `width` pixels wide from (`x0`, `y0`) to (`x1`, `y1`) with round ends, covered by distance.
    pub(crate) fn line(&mut self, x0: f32, y0: f32, x1: f32, y1: f32, width: f32, c: Rgb) {
        let hw = (width * 0.5).max(0.35);
        let (dx, dy) = (x1 - x0, y1 - y0);
        let len2 = dx * dx + dy * dy;
        let dist = |px: f32, py: f32| {
            let t = if len2 > 0.0 { (((px - x0) * dx + (py - y0) * dy) / len2).clamp(0.0, 1.0) } else { 0.0 };
            let (qx, qy) = (x0 + t * dx - px, y0 + t * dy - py);
            (qx * qx + qy * qy).sqrt()
        };
        let pad = hw + 1.5;
        let (w, h) = (self.width as f32, self.height as f32);
        let steep = dy.abs() > dx.abs();
        let (a0, a1) = if steep { (y0.min(y1) - pad, y0.max(y1) + pad) } else { (x0.min(x1) - pad, x0.max(x1) + pad) };
        let limit = if steep { h } else { w };
        let (a0, a1) = (a0.max(0.0).floor() as i64, a1.min(limit - 1.0).ceil() as i64);
        let slope = if steep { if dy != 0.0 { dx / dy } else { 0.0 } } else if dx != 0.0 { dy / dx } else { 0.0 };
        let reach = pad * (1.0 + slope * slope).sqrt();
        for a in a0..=a1 {
            let ac = a as f32 + 0.5;
            let (s, e) = if steep { (y0, x0) } else { (x0, y0) };
            let centre = e + (ac - s) * slope;
            let (b0, b1) = ((centre - reach).floor() as i64, (centre + reach).ceil() as i64);
            for b in b0..=b1 {
                let (px, py) = if steep { (b, a) } else { (a, b) };
                let cov = (hw + 0.5 - dist(px as f32 + 0.5, py as f32 + 0.5)).clamp(0.0, 1.0);
                if cov > 0.0 {
                    self.blend(px, py, c, cov);
                }
            }
        }
    }

    /// A box of opacity `a` over pixels `x0..x1` by `y0..y1`.
    pub(crate) fn fill(&mut self, x0: f32, y0: f32, x1: f32, y1: f32, c: Rgb, a: f32) {
        let (xs, xe) = (x0.max(0.0).round() as i64, x1.min(self.width as f32).round() as i64);
        let (ys, ye) = (y0.max(0.0).round() as i64, y1.min(self.height as f32).round() as i64);
        for y in ys..ye {
            for x in xs..xe {
                self.blend(x, y, c, a);
            }
        }
    }

    /// `text` in the label font at `scale` pixels per font pixel, centred on (`cx`, `cy`) over a dark plate.
    pub(crate) fn label(&mut self, text: &str, cx: f32, cy: f32, scale: usize, ink: Rgb, plate: Rgb) {
        if text.is_empty() {
            return;
        }
        let k = scale.max(1);
        let tw = (font::text_width(text) * k) as f32;
        let th = (7 * k) as f32;
        let pad = 2.0 * k as f32;
        let left = (cx - tw * 0.5).round();
        let top = (cy - th * 0.5).round();
        self.fill(left - pad, top - pad, left + tw + pad, top + th + pad + (2 * k) as f32, plate, 0.62);
        for (i, ch) in text.chars().enumerate() {
            let rows = font::rows(ch);
            let gx = left as i64 + (i * font::ADVANCE * k) as i64;
            for (r, bits) in rows.iter().enumerate() {
                for col in 0..font::WIDTH {
                    if bits & (1 << (font::WIDTH - 1 - col)) == 0 {
                        continue;
                    }
                    for yy in 0..k {
                        for xx in 0..k {
                            self.blend(gx + (col * k + xx) as i64, top as i64 + (r * k + yy) as i64, ink, 1.0);
                        }
                    }
                }
            }
        }
    }
}