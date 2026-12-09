//! The movie formats, the encoder each one prefers from what ffmpeg lists, and the ffmpeg arguments of each encoder.
#![cfg_attr(target_arch = "wasm32", allow(dead_code))]

/// A movie container and the codec family it holds.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Format {
    Mp4,
    Webm,
    Mov,
    Gif,
}

impl Format {
    pub(crate) const ALL: [Format; 4] = [Format::Mp4, Format::Webm, Format::Mov, Format::Gif];

    pub(crate) fn parse(s: &str) -> Option<Format> {
        match s.trim().trim_start_matches('.').to_ascii_lowercase().as_str() {
            "mp4" | "m4v" => Some(Format::Mp4),
            "webm" => Some(Format::Webm),
            "mov" | "prores" => Some(Format::Mov),
            "gif" => Some(Format::Gif),
            _ => None,
        }
    }

    /// The name, which is also the file extension and ffmpeg's muxer name.
    pub(crate) fn name(self) -> &'static str {
        match self {
            Format::Mp4 => "mp4",
            Format::Webm => "webm",
            Format::Mov => "mov",
            Format::Gif => "gif",
        }
    }

    /// True when the codec needs an even width and height.
    fn even(self) -> bool {
        !matches!(self, Format::Gif)
    }

    /// The movie's size for frames of `width` x `height` (the odd row and column cropped where the codec needs it).
    pub(crate) fn size(self, width: u32, height: u32) -> (u32, u32) {
        if self.even() {
            (width & !1, height & !1)
        } else {
            (width, height)
        }
    }
}

/// The hardware H.264 encoders tried for MP4, in order, when ffmpeg lists them.
pub(crate) const HARDWARE_H264: [&str; 6] = ["h264_videotoolbox", "h264_nvenc", "h264_qsv", "h264_amf", "h264_mf", "h264_vaapi"];

/// Every encoder FormShot can use.
pub(crate) const OURS: [&str; 11] =
    ["h264_videotoolbox", "h264_nvenc", "h264_qsv", "h264_amf", "h264_mf", "h264_vaapi", "libx264", "mpeg4", "libvpx-vp9", "prores_ks", "gif"];

/// The encoders to try for `format`, best first: a hardware H.264 encoder that opens here, libx264 when this
/// ffmpeg has it (the family's LGPL build never does), then MPEG-4 Part 2 for MP4; VP9, ProRes and GIF otherwise.
pub(crate) fn candidates(format: Format, listed: &dyn Fn(&str) -> bool, hardware_ok: &mut dyn FnMut(&str) -> bool) -> Vec<&'static str> {
    match format {
        Format::Mp4 => {
            let mut out: Vec<&'static str> = HARDWARE_H264.iter().copied().filter(|e| listed(e) && hardware_ok(e)).collect();
            out.extend(["libx264", "mpeg4"].into_iter().filter(|e| listed(e)));
            out
        }
        Format::Webm => ["libvpx-vp9"].into_iter().filter(|e| listed(e)).collect(),
        Format::Mov => ["prores_ks"].into_iter().filter(|e| listed(e)).collect(),
        Format::Gif => ["gif"].into_iter().filter(|e| listed(e)).collect(),
    }
}

/// What a format needs that ffmpeg did not list, for the refusal.
pub(crate) fn needs(format: Format) -> &'static str {
    match format {
        Format::Mp4 => "an H.264 encoder (hardware or libx264) or mpeg4",
        Format::Webm => "the libvpx-vp9 encoder",
        Format::Mov => "the prores_ks encoder",
        Format::Gif => "the gif encoder",
    }
}

/// The codec an encoder writes, in words.
pub(crate) fn codec(encoder: &str, alpha: bool) -> &'static str {
    match encoder {
        "mpeg4" => "MPEG-4 Part 2",
        "libvpx-vp9" => "VP9",
        "prores_ks" if alpha => "ProRes 4444",
        "prores_ks" => "ProRes 422",
        "gif" => "GIF",
        _ => "H.264",
    }
}

/// True for the hardware encoders.
pub(crate) fn hardware(encoder: &str) -> bool {
    HARDWARE_H264.contains(&encoder)
}

/// Arguments a hardware encoder needs before the input (the VA-API device).
pub(crate) fn device_args(encoder: &str) -> Vec<String> {
    match encoder {
        "h264_vaapi" => vec!["-vaapi_device".into(), "/dev/dri/renderD128".into()],
        _ => Vec::new(),
    }
}

/// The upload filter a hardware encoder needs at the end of the chain.
pub(crate) fn hardware_filter(encoder: &str) -> Option<String> {
    match encoder {
        "h264_vaapi" => Some("format=nv12,hwupload".into()),
        "h264_qsv" => Some("format=nv12".into()),
        _ => None,
    }
}

/// What the encode knows about the movie.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Settings {
    pub format: Format,
    pub fps: f32,
    pub quality: u32,
    pub width: u32,
    pub height: u32,
    pub alpha: bool,
    pub gif_width: u32,
}

/// The frame rate as ffmpeg takes it: whole numbers as they are, the NTSC rates as n*1000/1001, others as a
/// fraction over 1000.
pub(crate) fn rate(fps: f32) -> String {
    let fps = fps.clamp(0.1, 1000.0) as f64;
    for n in [24.0, 30.0, 60.0, 120.0] {
        if (fps - n * 1000.0 / 1001.0).abs() < 0.005 {
            return format!("{}/1001", n * 1000.0);
        }
    }
    if (fps - fps.round()).abs() < 1e-4 {
        return format!("{}", fps.round() as u32);
    }
    let (mut a, mut b) = ((fps * 1000.0).round() as u64, 1000u64);
    let mut g = (a, b);
    while g.1 != 0 {
        g = (g.1, g.0 % g.1);
    }
    a /= g.0.max(1);
    b /= g.0.max(1);
    format!("{a}/{b}")
}

fn lerp(q: u32, at1: f32, at100: f32) -> f32 {
    let t = (q.clamp(1, 100) - 1) as f32 / 99.0;
    at1 + (at100 - at1) * t
}

/// The ffmpeg arguments between the input and the output file: filters, codec, quality and container flags.
pub(crate) fn output_args(encoder: &str, s: &Settings) -> Vec<String> {
    let mut a: Vec<String> = Vec::new();
    let mut push = |xs: &[&str]| a.extend(xs.iter().map(|x| x.to_string()));
    let q = s.quality;
    if s.format == Format::Gif {
        let colours = lerp(q, 32.0, 256.0).round() as u32;
        let dither = if q >= 50 { "sierra2_4a" } else { "bayer:bayer_scale=4" };
        let scale = if s.gif_width > 0 { format!("scale='min(iw,{})':-1:flags=lanczos,", s.gif_width) } else { String::new() };
        let graph = format!("[0:v]{scale}split[a][b];[a]palettegen=max_colors={colours}:stats_mode=diff[p];[b][p]paletteuse=dither={dither}:diff_mode=rectangle");
        push(&["-filter_complex", &graph, "-c:v", "gif", "-loop", "0"]);
        return a;
    }
    let mut chain: Vec<String> = Vec::new();
    if s.format.even() {
        chain.push("crop=trunc(iw/2)*2:trunc(ih/2)*2".into());
    }
    let pix = match encoder {
        "prores_ks" if s.alpha => "yuva444p10le",
        "prores_ks" => "yuv422p10le",
        _ => "yuv420p",
    };
    match hardware_filter(encoder) {
        Some(f) => chain.push(f),
        None => chain.push(format!("format={pix}")),
    }
    push(&["-vf", &chain.join(",")]);
    match encoder {
        "libx264" => {
            let crf = lerp(q, 35.0, 14.0).round().to_string();
            push(&["-c:v", "libx264", "-preset", "medium", "-crf", &crf, "-pix_fmt", "yuv420p"]);
        }
        "mpeg4" => {
            let qv = lerp(q, 24.0, 2.0).round().to_string();
            push(&["-c:v", "mpeg4", "-q:v", &qv, "-pix_fmt", "yuv420p"]);
        }
        "libvpx-vp9" => {
            let crf = lerp(q, 52.0, 15.0).round().to_string();
            push(&["-c:v", "libvpx-vp9", "-crf", &crf, "-b:v", "0", "-row-mt", "1", "-deadline", "good", "-cpu-used", "4", "-pix_fmt", "yuv420p"]);
        }
        "prores_ks" => {
            let profile = if s.alpha {
                "4"
            } else if q >= 90 {
                "3"
            } else if q < 40 {
                "1"
            } else {
                "2"
            };
            push(&["-c:v", "prores_ks", "-profile:v", profile, "-vendor", "apl0", "-pix_fmt", pix]);
        }
        hw => {
            let (w, h) = if s.width > 0 && s.height > 0 { (s.width, s.height) } else { (1920, 1080) };
            let bits = (w as f64 * h as f64 * s.fps.max(1.0) as f64 * lerp(q, 0.03, 0.3) as f64).round().max(200_000.0) as u64;
            push(&["-c:v", hw, "-b:v", &bits.to_string()]);
            if hardware_filter(hw).is_none() {
                push(&["-pix_fmt", "yuv420p"]);
            }
        }
    }
    if s.format == Format::Mp4 || s.format == Format::Mov {
        push(&["-movflags", "+faststart"]);
    }
    a
}
