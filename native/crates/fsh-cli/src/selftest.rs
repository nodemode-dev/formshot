use crate::{load, mean_abs_difference, parse, select_device, Failure, Outcome};
use fsh_commands::{Engine, EngineOptions, StillOptions};
use serde_json::{json, Value};

const WIDTH: u32 = 256;
const HEIGHT: u32 = 160;
const PARITY: f64 = 0.005;

struct Row {
    device: String,
    backend: String,
    name: String,
    drew: String,
    seconds: Option<f64>,
    rms: Option<f64>,
    mad: Option<f64>,
    result: &'static str,
    note: Option<String>,
}

fn rms_difference(a: &fsh_io::FloatPicture, b: &fsh_io::FloatPicture) -> Option<f64> {
    if (a.width, a.height) != (b.width, b.height) || a.data.is_empty() {
        return None;
    }
    let (ca, cb) = (a.channels.max(3) as usize, b.channels.max(3) as usize);
    let pixels = (a.width as usize) * (a.height as usize);
    let mut sum = 0.0f64;
    for p in 0..pixels {
        for c in 0..3 {
            let d = a.data[p * ca + c] as f64 - b.data[p * cb + c] as f64;
            sum += d * d;
        }
    }
    Some((sum / (pixels * 3) as f64).sqrt())
}

/// Why a CPU picture cannot be the reference: not finite, or black.
fn unsound(pic: &fsh_io::FloatPicture) -> Option<&'static str> {
    let ch = pic.channels.max(3) as usize;
    let rgb = pic.data.chunks(ch).flat_map(|px| px.iter().take(3));
    let (mut sum, mut n) = (0.0f64, 0usize);
    for v in rgb {
        if !v.is_finite() {
            return Some("the CPU picture holds values that are not finite");
        }
        sum += *v as f64;
        n += 1;
    }
    if n == 0 || sum / n as f64 <= 1e-6 {
        return Some("the CPU picture is black");
    }
    None
}

fn short(s: &str, n: usize) -> String {
    let s = s.replace('|', "/");
    if s.chars().count() <= n {
        s
    } else {
        format!("{}...", s.chars().take(n - 3).collect::<String>())
    }
}

/// `selftest`: the sample scene at 256 by 160 on every device the machine lists, the CPU first as the reference;
/// each GPU passes when its picture is within the GPU parity bar of the CPU's (mean absolute linear difference at
/// most 0.005 at equal samples). Exit 1 when a device that is there fails.
pub(crate) fn run(args: &[String]) -> Outcome {
    let p = parse(args, &["samples", "threads", "report"])?;
    if let Some(extra) = p.positional.first() {
        return Err(Failure::Usage(format!("selftest takes no argument \"{extra}\"")));
    }
    let samples: u32 = p.number("samples")?.unwrap_or(32).max(1);
    let threads: usize = p.number("threads")?.unwrap_or(0);
    let probe = Engine::with_options(EngineOptions { threaded: false, threads });
    let listed = crate::run(&probe, "render.devices", json!({}))?;
    let mut devices: Vec<Value> = listed["devices"].as_array().cloned().unwrap_or_default();
    devices.sort_by_key(|d| d["kind"] != "cpu");
    let tmp = std::env::temp_dir().join(format!("formshot-selftest-{}.hdr", std::process::id()));
    let mut rows: Vec<Row> = Vec::new();
    let mut reference: Option<fsh_io::FloatPicture> = None;
    let started = std::time::Instant::now();
    for d in &devices {
        let id = d["id"].as_str().unwrap_or("").to_string();
        let mut row = Row {
            device: id.clone(),
            backend: d["backend"].as_str().unwrap_or("").to_string(),
            name: d["name"].as_str().unwrap_or("").to_string(),
            drew: "-".into(),
            seconds: None,
            rms: None,
            mad: None,
            result: "failed",
            note: None,
        };
        if d["available"] != true {
            row.result = "skipped";
            row.note = Some(format!("unavailable: {}", d["reason"].as_str().unwrap_or("refused")));
            rows.push(row);
            continue;
        }
        eprintln!("formshot-engine: self-test on {id}");
        let engine = Engine::with_options(EngineOptions { threaded: false, threads });
        load(&engine, "sample", &json!({}))?;
        let selected = select_device(&engine, &id)?;
        let opts = StillOptions {
            path: tmp.clone(),
            width: Some(WIDTH),
            height: Some(HEIGHT),
            samples: Some(samples),
            seed: Some(1),
            threads: Some(threads),
            denoise: Some(false),
            ..StillOptions::default()
        };
        match engine.render_still(&opts, &mut |_, _| {}) {
            Err(e) => row.note = Some(e.to_string()),
            Ok(r) => {
                row.drew = r.device.clone();
                row.seconds = Some(r.seconds);
                row.note = r.note.or(selected);
                let pic = std::fs::read(&tmp).ok().and_then(|b| fsh_io::read_hdr(&b).ok());
                match (pic, &reference) {
                    (None, _) => row.note = Some("the picture could not be read back".into()),
                    (Some(_), _) if r.device != id => row.result = "fell back",
                    (Some(pic), None) if id == "cpu" => match unsound(&pic) {
                        Some(why) => row.note = Some(why.into()),
                        None => {
                            row.rms = Some(0.0);
                            row.mad = Some(0.0);
                            row.result = "reference";
                            reference = Some(pic);
                        }
                    },
                    (Some(_), None) => row.note = Some("no CPU reference picture to compare with".into()),
                    (Some(pic), Some(cpu)) => {
                        row.rms = rms_difference(cpu, &pic);
                        row.mad = mean_abs_difference(cpu, &pic);
                        row.result = match row.mad {
                            Some(m) if m <= PARITY => "pass",
                            Some(_) => "differs",
                            None => "failed",
                        };
                    }
                }
            }
        }
        rows.push(row);
    }
    let _ = std::fs::remove_file(&tmp);
    let failed = rows.iter().filter(|r| !matches!(r.result, "pass" | "reference" | "skipped")).count();
    let tried = rows.iter().filter(|r| r.result != "skipped").count();
    let mut md = String::new();
    md.push_str("# FormShot self-test\n\n");
    md.push_str(&format!(
        "formshot-engine {}, built-in sample scene {WIDTH}x{HEIGHT}, {samples} samples per pixel, seed 1, no denoise. RMS and MAD are the root mean square and mean absolute linear differences from the CPU picture; a GPU passes at MAD 0.005 or less.\n\n",
        fsh_commands::VERSION
    ));
    md.push_str("| Device | Backend | Drew | Render s | RMS | MAD | Result |\n| --- | --- | --- | ---: | ---: | ---: | --- |\n");
    let num = |v: Option<f64>, prec: usize| v.map(|v| format!("{v:.prec$}")).unwrap_or_else(|| "-".into());
    for r in &rows {
        md.push_str(&format!("| {} | {} | {} | {} | {} | {} | {} |\n", r.device, short(&r.backend, 12), r.drew, num(r.seconds, 2), num(r.rms, 5), num(r.mad, 5), r.result));
    }
    md.push('\n');
    for r in &rows {
        md.push_str(&format!("- {}: {}{}\n", r.device, short(&r.name, 60), r.note.as_ref().map(|n| format!("; {}", short(n, 160))).unwrap_or_default()));
    }
    md.push_str(&format!(
        "\n{} of {tried} devices passed, {} skipped, in {:.1} s.\n",
        tried - failed,
        rows.len() - tried,
        started.elapsed().as_secs_f64()
    ));
    print!("{md}");
    if let Some(path) = p.value("report") {
        std::fs::write(path, &md).map_err(|e| Failure::Run(format!("{path}: {e}")))?;
    }
    if failed > 0 {
        return Err(Failure::Run(format!("self-test: {failed} of {tried} devices did not pass")));
    }
    Ok(())
}
