use fsh_commands::{files, parse_tone_map, Engine, EngineError, EngineOptions, StillOptions};
use serde_json::{json, Value};
use std::io::{BufRead, Write};
use std::path::{Path, PathBuf};
use std::process::ExitCode;
use std::time::Instant;

mod farm_cli;
mod guide;
mod selftest;
mod setups;
mod worker_cli;

const USAGE: &str = "formshot-engine 0.20.0, the FormShot engine

Usage:
  formshot-engine render <input> <output.png|.hdr|.exr|.jpg|.tif|.psd|.mp4|.webm|.mov|.gif> [options]
      input: a model (glb, gltf, obj, stl, ply), a .fshot project, or the word sample
      --samples N      samples per pixel (default: the document's)
      --width W        image width in pixels (default: the document's)
      --height H       image height in pixels
      --threads T      worker threads, 0 for every core (default 0)
      --seed S         sampler seed
      --exposure E     exposure in stops
      --tonemap T      neutral, agx, aces, srgb, raw or ocio:<config.ocio>[#<display>[#<view>[#<looks>]]]
      --denoise        run the denoiser on the result
      --environment E  studio or sky
      --transparent    transparent background (straight alpha)
      --device D       cpu (default), gpu (the best adapter) or gpu:<n> from devices; a GPU that cannot
                       render this scene falls back to the CPU and the output says why
      --passes P       render passes written beside the beauty, comma separated (names or the groups all,
                       light, data, id, cryptomatte); exr and psd hold them as layers, the other formats
                       write <output>_<pass> files
      --format F       exr, psd, png, jpeg or tiff (default: the output's extension); with --passes, --format,
                       --depth, --float or a jpg, tif or psd output the render goes through the render queue
      --depth D        8 or 16 bits for png, psd and tiff
      --float          32-bit float scene-linear tiff
      --frames A-B     render frames A to B of the animation (from 1) as <output>_<frame> files
      --turntable N    add a turntable of N frames to the working copy and render every frame
      an .mp4, .webm, .mov or .gif output renders every frame and encodes a movie with ffmpeg
      (FORMSHOT_FFMPEG, the Form family's install folder, or the PATH):
      --fps F          movie frame rate (default: the animation's)
      --quality Q      movie quality 1 to 100 (default 80)
      --keep-frames D  keep the movie's frames in folder D
      --motion-blur[=no]  turn the document's motion blur on (or off): frames of an animation blur what moves
                       while the shutter is open (CPU and GPU)
      --spectral[=no]  turn spectral rendering on (or off) for this render (CPU and GPU)
      render setups of a project, by name (exact, else the id, else ignoring case); an unknown name is refused
      before anything renders and the message lists the names there are:
      --studio S       apply a studio preset (id, name or a preset .json file) first
      --shot S         apply a shot (by name or id)
      --config C       apply a configuration of the configurator (config.list names them; after the shot,
                       so its materials win over a shot that keeps variants)
      --camera C       render through this saved camera (applied last)
      --all-configs    render every valid configuration, one output each
      --all-shots      render every shot, one output each (with --all-configs, every pair)
      --name T         file name without extension for each output, in the output's folder; tokens {name}
                       (the configuration and shot), {shot}, {config} and {frame} (4 digits); default
                       <output stem>_{name} for --all-shots and --all-configs
      --skip-existing  leave out every output (and every frame of a sequence) whose file exists
      every option without a value (--denoise, --transparent, --float, ...) also takes =yes or =no
      and the import options below
  formshot-engine info <file> [import options] [--json]
                                                  what a model or .fshot project holds; for a model, also the
                                                  probe result and the options the import used
  formshot-engine probe <file> [--json]           read a model without importing it: format, declared and guessed
                                                  units, up axis, bounds in file units, counts and warnings
  formshot-engine reimport <project.fshot> [output.fshot] [--json]
                                                  read every imported model of a project again (file.reimport)
                                                  and save the result over the project or to output
  formshot-engine convert <input> <output.fshot|.glb> [import options]
  import options (render, convert and info, for model files):
      --units U        unit the model is in: auto (default: declared, else guessed from its size), mm, cm, m, in, ft
      --up A           axis that points up in the model: auto (default), y or z
      --floor[=no]     stand the model on the floor (default yes)
      --center[=yes]   move the model's footprint centre to the origin (default no)
      --merge[=yes]    put everything the model holds under one group (default no)
  formshot-engine devices [--json]                the CPU and every GPU adapter on this machine
  formshot-engine bench [options]                 time each device to a fixed sample count on the sample scene,
                                                  count its rays and compare its picture with the CPU's
      --samples N      samples per pixel (default 16)
      --width W        image width (default 320)
      --height H       image height (default 240)
      --threads T      CPU worker threads, 0 for every core (default 0)
      --json           the table as JSON
      FORMSHOT_GPU_FEATURES=allow lets the GPU engine draw scenes it lists only feature refusals for
      FORMSHOT_GPU_FAULT=refuse|open|pass forces a GPU refusal, a failed open or a lost device (development)
  formshot-engine selftest [options]              render a built-in 256x160 scene on every device and print a
                                                  Markdown report: time and RMS difference from the CPU picture
      --samples N      samples per pixel (default 32)
      --threads T      CPU worker threads, 0 for every core (default 0)
      --report FILE    also write the report to FILE
  formshot-engine guide [PAGE] [--json]           the guide for agents and scripts (help.guide): its pages, or one
                                                  page with its examples
  formshot-engine worker [--bind ADDR] [--port N] [--name NAME] [--slots N] [--threads N] [--device D]
                         [--cache DIR] [--once]
                                                  render jobs for dispatchers on other machines (the render farm);
                                                  listens on 127.0.0.1:7740 unless --bind names another address;
                                                  worker --help explains each option
  formshot-engine farm token|workers|submit ...   the farm token, the workers and batches sent to them
  formshot-engine catalogue                       every command as JSON
  formshot-engine dispatch [--journal DIR]        JSON lines on stdin: {\"id\",\"name\",\"args\"} -> {\"id\",\"result\",\"meta\"} or {\"id\",\"error\",\"meta\"};
                                                  meta is {\"revision\",\"content_revision\"} after the command
      --journal DIR    keep a crash journal in a session folder under DIR (default: $FORMSHOT_JOURNAL_DIR, else none)
  formshot-engine version
  formshot-engine help
";

const JOURNAL_ENV: &str = "FORMSHOT_JOURNAL_DIR";

enum Failure {
    Usage(String),
    Run(String),
}

impl From<EngineError> for Failure {
    fn from(e: EngineError) -> Self {
        Failure::Run(e.to_string())
    }
}

type Outcome = Result<(), Failure>;

fn main() -> ExitCode {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let result = match args.first().map(String::as_str) {
        None | Some("help") | Some("--help") | Some("-h") => {
            print!("{USAGE}");
            Ok(())
        }
        Some("version") | Some("--version") | Some("-V") => {
            println!("formshot-engine {} (project format {})", fsh_commands::VERSION, files::FORMAT_VERSION);
            Ok(())
        }
        Some("catalogue") => {
            println!("{}", fsh_commands::catalogue());
            Ok(())
        }
        Some("devices") => devices(&args[1..]),
        Some("bench") => bench(&args[1..]),
        Some("selftest") => selftest::run(&args[1..]),
        Some("guide") => guide::run(&args[1..]),
        Some("render") => render(&args[1..]),
        Some("info") => info(&args[1..]),
        Some("probe") => probe(&args[1..]),
        Some("reimport") => reimport(&args[1..]),
        Some("convert") => convert(&args[1..]),
        Some("dispatch") => dispatch(&args[1..]),
        Some("worker") => worker_cli::run(&args[1..]),
        Some("farm") => farm_cli::run(&args[1..]),
        Some(other) => Err(Failure::Usage(format!("unknown command \"{other}\""))),
    };
    match result {
        Ok(()) => ExitCode::SUCCESS,
        Err(Failure::Usage(m)) => {
            eprintln!("formshot-engine: {m}\n\n{USAGE}");
            ExitCode::from(2)
        }
        Err(Failure::Run(m)) => {
            eprintln!("formshot-engine: {m}");
            ExitCode::from(1)
        }
    }
}

struct Parsed {
    positional: Vec<String>,
    options: Vec<(String, Option<String>)>,
}

/// Options that take no value: `--name` is yes, `--name=yes` or `--name=no` (also true, false, on, off, 1, 0) say so.
const FLAGS: &[&str] = &[
    "denoise", "transparent", "json", "floor", "center", "merge", "float", "motion-blur", "spectral", "all-shots", "all-configs", "skip-existing",
];

const IMPORT_OPTIONS: &[&str] = &["units", "up", "floor", "center", "merge"];

fn with_import_options(known: &[&'static str]) -> Vec<&'static str> {
    known.iter().chain(IMPORT_OPTIONS).copied().collect()
}

fn parse(args: &[String], known: &[&str]) -> Result<Parsed, Failure> {
    let mut p = Parsed { positional: Vec::new(), options: Vec::new() };
    let mut i = 0;
    while i < args.len() {
        let a = &args[i];
        if let Some(name) = a.strip_prefix("--") {
            let (name, inline) = match name.split_once('=') {
                Some((n, v)) => (n.to_string(), Some(v.to_string())),
                None => (name.to_string(), None),
            };
            if !known.contains(&name.as_str()) {
                return Err(Failure::Usage(format!("unknown option --{name}")));
            }
            if FLAGS.contains(&name.as_str()) {
                if let Some(v) = &inline {
                    yes_no(&name, v)?;
                }
                p.options.push((name, inline));
            } else if let Some(v) = inline {
                p.options.push((name, Some(v)));
            } else {
                i += 1;
                let v = args.get(i).ok_or_else(|| Failure::Usage(format!("--{name} needs a value")))?;
                p.options.push((name, Some(v.clone())));
            }
        } else {
            p.positional.push(a.clone());
        }
        i += 1;
    }
    Ok(p)
}

fn yes_no(name: &str, v: &str) -> Result<bool, Failure> {
    match v.to_ascii_lowercase().as_str() {
        "yes" | "true" | "on" | "1" => Ok(true),
        "no" | "false" | "off" | "0" => Ok(false),
        other => Err(Failure::Usage(format!("--{name} takes yes or no, got \"{other}\""))),
    }
}

impl Parsed {
    fn value(&self, name: &str) -> Option<&str> {
        self.options.iter().rev().find(|(n, _)| n == name).and_then(|(_, v)| v.as_deref())
    }

    /// True when the flag is given without a value or with a yes value (checked by `parse`).
    fn flag(&self, name: &str) -> bool {
        matches!(self.switch(name), Ok(Some(true)))
    }

    /// A flag that may also be written `--name=yes` or `--name=no`; `None` when absent.
    fn switch(&self, name: &str) -> Result<Option<bool>, Failure> {
        let Some((_, v)) = self.options.iter().rev().find(|(n, _)| n == name) else { return Ok(None) };
        v.as_deref().map_or(Ok(true), |v| yes_no(name, v)).map(Some)
    }

    /// The import options given on the command line, as `file.import` and `import.probe` arguments.
    fn import_args(&self) -> Result<Value, Failure> {
        let mut a = json!({});
        if let Some(u) = self.value("units") {
            if !["auto", "mm", "cm", "m", "in", "ft"].contains(&u) {
                return Err(Failure::Usage(format!("--units must be auto, mm, cm, m, in or ft, got \"{u}\"")));
            }
            a["units"] = json!(u);
        }
        if let Some(up) = self.value("up") {
            if !["auto", "y", "z"].contains(&up) {
                return Err(Failure::Usage(format!("--up must be auto, y or z, got \"{up}\"")));
            }
            a["up_axis"] = json!(up);
        }
        for (flag, key) in [("floor", "stand_on_floor"), ("center", "center"), ("merge", "merge")] {
            if let Some(b) = self.switch(flag)? {
                a[key] = json!(b);
            }
        }
        Ok(a)
    }

    fn number<T: std::str::FromStr>(&self, name: &str) -> Result<Option<T>, Failure> {
        match self.value(name) {
            None => Ok(None),
            Some(v) => v.parse::<T>().map(Some).map_err(|_| Failure::Usage(format!("--{name} needs a number, got \"{v}\""))),
        }
    }
}

fn run(engine: &Engine, name: &str, args: Value) -> Result<Value, Failure> {
    worker_cli::checkpoint()?;
    let reply = engine.dispatch_value(name, args).map_err(|e| Failure::Run(format!("{name}: {e}")))?;
    worker_cli::observe(name, &reply);
    Ok(reply)
}

fn is_project(input: &str) -> bool {
    Path::new(input).extension().and_then(|e| e.to_str()).is_some_and(|e| e.eq_ignore_ascii_case("fshot"))
}

/// Opens `input` (a model, a project or the word sample); `import` holds the import options for models.
fn load(engine: &Engine, input: &str, import: &Value) -> Result<Value, Failure> {
    let given = import.as_object().is_some_and(|o| !o.is_empty());
    if input == "sample" || is_project(input) {
        if given {
            eprintln!("formshot-engine: note: --units, --up, --floor, --center and --merge apply to model files only");
        }
        if input == "sample" {
            return run(engine, "file.new", json!({"template": "sample", "title": "Sample"}));
        }
    }
    let path = Path::new(input);
    if !path.is_file() {
        return Err(Failure::Run(format!("{input}: no such file")));
    }
    let mut args = import.clone();
    args["path"] = json!(input);
    if is_project(input) {
        return run(engine, "file.open", args);
    }
    let title = path.file_stem().and_then(|s| s.to_str()).unwrap_or("Untitled");
    run(engine, "file.new", json!({"title": title}))?;
    args["frame"] = json!(true);
    let job = run(engine, "import.start", args)?["job"].clone();
    let start = Instant::now();
    let mut shown = String::new();
    loop {
        let s = run(engine, "import.status", json!({"job": job}))?;
        match s["state"].as_str() {
            Some("done") => return Ok(json!({"import": s["result"]})),
            Some("running") => {}
            _ => return Err(Failure::Run(format!("{input}: {}", s["error"]["message"].as_str().unwrap_or("the import stopped")))),
        }
        let stage = s["stage"].as_str().unwrap_or("").to_string();
        if start.elapsed().as_secs_f64() > 1.0 && stage != shown {
            eprintln!("formshot-engine: importing {input}: {stage}, {:.0}%", s["fraction"].as_f64().unwrap_or(0.0) * 100.0);
            shown = stage;
        }
        std::thread::sleep(std::time::Duration::from_millis(50));
    }
}

fn render(args: &[String]) -> Outcome {
    let known = with_import_options(&[
        "samples", "width", "height", "threads", "seed", "exposure", "tonemap", "denoise", "environment", "transparent", "device", "passes", "format", "depth", "float",
        "frames", "turntable", "fps", "quality", "keep-frames", "motion-blur", "spectral", "camera", "shot", "config", "studio", "all-shots",
        "all-configs", "name", "skip-existing",
    ]);
    let p = parse(args, &known)?;
    let [input, output] = p.positional.as_slice() else {
        return Err(Failure::Usage("render needs <input> and <output>".into()));
    };
    let import = p.import_args()?;
    let threads: usize = p.number("threads")?.unwrap_or(0);
    let engine = Engine::with_options(EngineOptions { threaded: false, threads });
    load(&engine, input, &import)?;
    let selected = select_device(&engine, p.value("device").unwrap_or("cpu"))?;
    setups::render(&engine, &p, output, selected)
}

fn is_movie(ext: &str) -> bool {
    MOVIES.contains(&ext)
}

fn is_sequence(p: &Parsed, ext: &str) -> bool {
    is_movie(ext) || ["frames", "turntable"].iter().any(|k| p.value(k).is_some())
}

fn is_queued(p: &Parsed, ext: &str) -> bool {
    ["passes", "format", "depth"].iter().any(|k| p.value(k).is_some()) || p.flag("float") || matches!(ext, "jpg" | "jpeg" | "tif" | "tiff" | "psd")
}

/// The document overrides of the command line, applied after a setup so they win over a shot's capture.
fn apply_overrides(engine: &Engine, p: &Parsed) -> Outcome {
    if let Some(env) = p.value("environment") {
        match env {
            "studio" | "sky" => {
                run(engine, "environment.set", json!({"mode": env}))?;
            }
            other => return Err(Failure::Usage(format!("--environment must be studio or sky, got \"{other}\""))),
        }
    }
    if let Some(on) = p.switch("motion-blur")? {
        run(engine, "render.set_settings", json!({"values": {"motion_blur": {"enabled": on}}}))?;
    }
    if let Some(on) = p.switch("spectral")? {
        run(engine, "render.set_settings", json!({"values": {"transport": {"spectral": {"enabled": on}}}}))?;
    }
    Ok(())
}

/// One render of the document as it is now to `output`: a sequence or movie, the queue, or the still path.
fn render_one(engine: &Engine, p: &Parsed, output: &str, selected: Option<String>, skip_existing: bool) -> Outcome {
    let ext = Path::new(output).extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    if is_sequence(p, &ext) {
        return render_sequence(engine, p, output, &ext, selected, skip_existing);
    }
    if is_queued(p, &ext) {
        return render_queued(engine, p, output, &ext, selected);
    }
    let threads: usize = p.number("threads")?.unwrap_or(0);
    let opts = StillOptions {
        path: PathBuf::from(output),
        format: None,
        width: p.number("width")?,
        height: p.number("height")?,
        samples: p.number("samples")?,
        seed: p.number("seed")?,
        threads: Some(threads),
        denoise: Some(p.flag("denoise")),
        exposure: p.number("exposure")?,
        tone_map: p.value("tonemap").map(parse_tone_map).transpose().map_err(|e| Failure::Usage(e.to_string()))?,
        transparent: p.flag("transparent"),
    };
    let start = Instant::now();
    let mut last = 0u32;
    let report = engine.render_still(&opts, &mut |done, target| {
        worker_cli::still_pass(done, target);
        if done == target || done >= last.saturating_mul(2).max(1) {
            eprintln!("formshot-engine: {done}/{target} samples, {:.1} s", start.elapsed().as_secs_f64());
            last = done;
        }
    })?;
    for w in &report.warnings {
        eprintln!("formshot-engine: warning: {w}");
    }
    println!("device: {} ({})", report.device, report.backend);
    if let Some(n) = report.note.as_ref().or(selected.as_ref()) {
        println!("note: {n}");
    }
    println!(
        "{} {}x{} {} samples in {:.2} s (scene build {:.2} s), {} rays, {:.2} Mrays/s, {}{} bytes",
        report.path.display(),
        report.width,
        report.height,
        report.samples,
        report.seconds,
        report.build_seconds,
        report.rays,
        report.rays as f64 / report.seconds.max(1e-9) / 1.0e6,
        if report.denoised { "denoised, " } else { "" },
        report.bytes
    );
    Ok(())
}

/// `render` through the render queue: passes, every output format, one file per pass where the format has no layers.
fn render_queued(engine: &Engine, p: &Parsed, output: &str, ext: &str, selected: Option<String>) -> Outcome {
    if let Some(e) = p.number::<f32>("exposure")? {
        run(engine, "image.set", json!({"exposure": e}))?;
    }
    if let Some(t) = p.value("tonemap") {
        let t = parse_tone_map(t).map_err(|e| Failure::Usage(e.to_string()))?;
        run(engine, "image.set", json!({"tone_map": t}))?;
    }
    let format = match p.value("format") {
        Some(f) => f.to_string(),
        None => match ext {
            "jpg" | "jpeg" => "jpeg",
            "tif" | "tiff" => "tiff",
            "psd" => "psd",
            "exr" => "exr",
            _ => "png",
        }
        .to_string(),
    };
    let out = std::path::absolute(output).map_err(|e| Failure::Run(format!("{output}: {e}")))?;
    let folder = out.parent().ok_or_else(|| Failure::Usage(format!("{output} has no folder")))?;
    let name = out.file_stem().and_then(|s| s.to_str()).ok_or_else(|| Failure::Usage(format!("{output} has no file name")))?;
    let mut args = json!({"folder": folder, "name": name, "format": format, "overwrite": true, "denoise": p.flag("denoise")});
    for k in ["width", "height", "samples", "seed", "depth"] {
        if let Some(v) = p.number::<u32>(k)? {
            args[k] = json!(v);
        }
    }
    if p.flag("transparent") {
        args["transparent"] = json!(true);
    }
    if p.flag("float") {
        args["float"] = json!(true);
    }
    if let Some(list) = p.value("passes") {
        args["passes"] = json!(list.split(',').map(str::trim).filter(|s| !s.is_empty()).collect::<Vec<_>>());
    }
    let added = run(engine, "render.queue_add", args)?;
    let id = added["ids"][0].as_u64().ok_or_else(|| Failure::Run("render.queue_add answered no job".into()))?;
    let start = Instant::now();
    let mut last = 0u64;
    let job = loop {
        let list = run(engine, "render.queue_list", json!({}))?;
        let job = list["jobs"].as_array().and_then(|a| a.iter().find(|j| j["id"].as_u64() == Some(id)).cloned()).unwrap_or(Value::Null);
        let (done, target) = (job["samples_done"].as_u64().unwrap_or(0), job["samples"].as_u64().unwrap_or(0));
        if done > last && (done == target || done >= last.saturating_mul(2).max(1)) {
            eprintln!("formshot-engine: {done}/{target} samples, {:.1} s", start.elapsed().as_secs_f64());
            last = done;
        }
        if matches!(job["state"].as_str(), Some("done" | "failed" | "cancelled") | None) {
            break job;
        }
        std::thread::sleep(std::time::Duration::from_millis(100));
    };
    for w in job["warnings"].as_array().into_iter().flatten() {
        eprintln!("formshot-engine: warning: {}", w.as_str().unwrap_or_default());
    }
    println!("device: {} ({})", job["drew"].as_str().unwrap_or("?"), job["backend"].as_str().unwrap_or("?"));
    if let Some(n) = job["note"].as_str().map(str::to_string).or(selected) {
        println!("note: {n}");
    }
    if job["state"] != "done" {
        let why = job["error"]["message"].as_str().unwrap_or("the job did not finish");
        return Err(Failure::Run(why.to_string()));
    }
    if let Some(d) = job["denoiser"].as_object() {
        println!("denoised: {} ({}){}", d["used"].as_str().unwrap_or("?"), d["quality"].as_str().unwrap_or("?"), d["note"].as_str().map(|n| format!(", {n}")).unwrap_or_default());
    }
    println!("{}x{} {} samples in {:.2} s", job["width"], job["height"], job["samples_done"], job["seconds"].as_f64().unwrap_or(0.0));
    for f in job["files"].as_array().into_iter().flatten() {
        println!("{} {} ({} bytes)", f["pass"].as_str().unwrap_or("?"), f["path"].as_str().unwrap_or("?"), f["bytes"]);
    }
    Ok(())
}

const MOVIES: [&str; 4] = ["mp4", "webm", "mov", "gif"];

/// `--turntable N`: a turntable rig of N frames added to the working copy through anim.turntable (the rigs'
/// command). The one place `render` depends on it: until the catalogue lists it, the option is reported unavailable.
fn add_turntable(engine: &Engine, frames: u32) -> Outcome {
    let catalogue = fsh_commands::catalogue_value();
    if !catalogue["commands"].as_array().is_some_and(|a| a.iter().any(|c| c["name"] == "anim.turntable")) {
        return Err(Failure::Run("--turntable is not available yet: this build has no anim.turntable command".into()));
    }
    run(engine, "anim.turntable", json!({"frames": frames}))?;
    Ok(())
}

fn frame_range(v: &str) -> Result<[u32; 2], Failure> {
    let bad = || Failure::Usage(format!("--frames takes A-B or A (frame numbers from 1), got \"{v}\""));
    let (a, b) = v.split_once('-').unwrap_or((v, v));
    let a: u32 = a.trim().parse().map_err(|_| bad())?;
    let b: u32 = b.trim().parse().map_err(|_| bad())?;
    if a == 0 || b < a {
        return Err(bad());
    }
    Ok([a, b])
}

/// The runs of frames whose beauty file under the sequence's folder, name and format does not exist yet, as
/// `frames` ranges for anim.render; the frames that exist are named on stdout.
fn missing_frames(engine: &Engine, p: &Parsed, args: &Value) -> Result<Vec<Option<[u32; 2]>>, Failure> {
    let [first, last] = match p.value("frames") {
        Some(f) => frame_range(f)?,
        None => {
            let n = run(engine, "anim.status", json!({}))?["frames"].as_u64().unwrap_or(1).max(1) as u32;
            [1, n]
        }
    };
    let folder = PathBuf::from(args["folder"].as_str().unwrap_or("."));
    let name = args["name"].as_str().unwrap_or("{frame}");
    let ext = fsh_io::write::Format::from_extension(args["format"].as_str().unwrap_or("png")).map(|f| f.extension()).unwrap_or("png");
    let mut runs: Vec<Option<[u32; 2]>> = Vec::new();
    let mut open: Option<[u32; 2]> = None;
    let mut present = 0u32;
    for f in first..=last {
        if folder.join(format!("{}.{ext}", name.replace("{frame}", &format!("{f:04}")))).exists() {
            present += 1;
            runs.extend(open.take().map(Some));
        } else {
            open = Some(open.map_or([f, f], |[a, _]| [a, f]));
        }
    }
    runs.extend(open.map(Some));
    if present > 0 {
        println!("skipped {present} of {} frames (the files exist)", last - first + 1);
    }
    Ok(runs)
}

/// `render` of an animation through anim.render: frames named `<output>_<frame>`, or, for an .mp4, .webm, .mov or
/// .gif output, a movie encoded by ffmpeg from frames in a hidden folder beside it (removed after, unless
/// `--keep-frames DIR` keeps them there). An output stem holding `{frame}` places the frame number there instead;
/// with `skip_existing` the frames whose beauty file exists are left out.
fn render_sequence(engine: &Engine, p: &Parsed, output: &str, ext: &str, selected: Option<String>, skip_existing: bool) -> Outcome {
    if let Some(e) = p.number::<f32>("exposure")? {
        run(engine, "image.set", json!({"exposure": e}))?;
    }
    if let Some(t) = p.value("tonemap") {
        let t = parse_tone_map(t).map_err(|e| Failure::Usage(e.to_string()))?;
        run(engine, "image.set", json!({"tone_map": t}))?;
    }
    if let Some(n) = p.number::<u32>("turntable")? {
        if n < 2 {
            return Err(Failure::Usage(format!("--turntable needs 2 frames or more, got {n}")));
        }
        add_turntable(engine, n)?;
    }
    let out = std::path::absolute(output).map_err(|e| Failure::Run(format!("{output}: {e}")))?;
    let folder = out.parent().ok_or_else(|| Failure::Usage(format!("{output} has no folder")))?.to_path_buf();
    let stem = out.file_stem().and_then(|s| s.to_str()).ok_or_else(|| Failure::Usage(format!("{output} has no file name")))?.to_string();
    let movie = MOVIES.contains(&ext);
    let mut args = json!({"overwrite": true, "denoise": p.flag("denoise")});
    for k in ["width", "height", "samples", "seed", "depth"] {
        if let Some(v) = p.number::<u32>(k)? {
            args[k] = json!(v);
        }
    }
    if p.flag("transparent") {
        args["transparent"] = json!(true);
    }
    if let Some(f) = p.value("frames") {
        args["frames"] = json!(frame_range(f)?);
    }
    if movie {
        let keep = p.value("keep-frames").map(std::path::absolute).transpose().map_err(|e| Failure::Run(format!("--keep-frames: {e}")))?;
        let frames = keep.clone().unwrap_or_else(|| folder.join(format!(".{stem}.{ext}.frames")));
        args["folder"] = json!(frames);
        args["name"] = json!("frame_{frame}");
        let mut video = json!({"format": ext, "folder": folder, "name": stem, "keep_frames": keep.is_some()});
        if let Some(f) = p.number::<f32>("fps")? {
            video["fps"] = json!(f);
        }
        if let Some(q) = p.number::<u32>("quality")? {
            video["quality"] = json!(q);
        }
        args["video"] = video;
    } else {
        let format = p.value("format").unwrap_or(match ext {
            "jpg" | "jpeg" => "jpeg",
            "tif" | "tiff" => "tiff",
            "psd" => "psd",
            "exr" => "exr",
            _ => "png",
        });
        args["format"] = json!(format);
        args["folder"] = json!(folder);
        args["name"] = json!(if stem.contains("{frame}") { stem.clone() } else { format!("{stem}_{{frame}}") });
        if p.flag("float") {
            args["float"] = json!(true);
        }
        if let Some(list) = p.value("passes") {
            args["passes"] = json!(list.split(',').map(str::trim).filter(|s| !s.is_empty()).collect::<Vec<_>>());
        }
    }
    let runs = if skip_existing && !movie { missing_frames(engine, p, &args)? } else { vec![None] };
    if runs.is_empty() {
        println!("skipped every frame of {} (the files exist)", out.display());
        return Ok(());
    }
    let mut ids: Vec<u64> = Vec::new();
    let mut movie_id = None;
    for range in runs {
        let mut a = args.clone();
        if let Some(r) = range {
            a["frames"] = json!(r);
        }
        let added = run(engine, "anim.render", a)?;
        ids.extend(added["ids"].as_array().into_iter().flatten().filter_map(Value::as_u64));
        movie_id = movie_id.or(added["movie"]["id"].as_u64());
    }
    let start = Instant::now();
    let mut shown = (usize::MAX, -1i64);
    let list = loop {
        let list = run(engine, "render.queue_list", json!({}))?;
        let jobs = list["jobs"].as_array().cloned().unwrap_or_default();
        let state = |id: u64| jobs.iter().find(|j| j["id"].as_u64() == Some(id)).map(|j| j["state"].as_str().unwrap_or("").to_string());
        let finished = |id: u64| state(id).is_none_or(|s| matches!(s.as_str(), "done" | "failed" | "cancelled"));
        let done = ids.iter().filter(|id| finished(**id)).count();
        let encoding = movie_id.and_then(|m| jobs.iter().find(|j| j["id"].as_u64() == Some(m))).filter(|j| j["state"] == "running").map(|j| (j["progress"].as_f64().unwrap_or(0.0) * 10.0) as i64).unwrap_or(-1);
        if (done, encoding) != shown {
            if encoding >= 0 {
                eprintln!("formshot-engine: encoding the movie, {}%, {:.1} s", encoding * 10, start.elapsed().as_secs_f64());
            } else if done < ids.len() || movie_id.is_none() {
                eprintln!("formshot-engine: {done}/{} frames, {:.1} s", ids.len(), start.elapsed().as_secs_f64());
            }
            shown = (done, encoding);
        }
        if ids.iter().chain(movie_id.iter()).all(|id| finished(*id)) {
            break jobs;
        }
        std::thread::sleep(std::time::Duration::from_millis(100));
    };
    let job = |id: u64| list.iter().find(|j| j["id"].as_u64() == Some(id)).cloned().unwrap_or(Value::Null);
    let first = ids.first().map(|id| job(*id)).unwrap_or(Value::Null);
    println!("device: {} ({})", first["drew"].as_str().unwrap_or("?"), first["backend"].as_str().unwrap_or("?"));
    if let Some(n) = first["note"].as_str().map(str::to_string).or(selected) {
        println!("note: {n}");
    }
    if let Some(bad) = ids.iter().map(|id| job(*id)).find(|j| j["state"] != "done") {
        let why = bad["error"]["message"].as_str().unwrap_or("the frame did not finish");
        return Err(Failure::Run(format!("frame {}: {why}", bad["frame"])));
    }
    println!("{} frames {}x{}, {} samples, in {:.2} s", ids.len(), first["width"], first["height"], first["samples"], start.elapsed().as_secs_f64());
    let Some(m) = movie_id.map(job) else {
        for j in ids.iter().map(|id| job(*id)) {
            for f in j["files"].as_array().into_iter().flatten() {
                println!("{} {} ({} bytes)", f["pass"].as_str().unwrap_or("?"), f["path"].as_str().unwrap_or("?"), f["bytes"]);
            }
        }
        return Ok(());
    };
    if m["state"] != "done" {
        return Err(Failure::Run(format!("the movie was not written: {}", m["error"]["message"].as_str().unwrap_or("the job did not finish"))));
    }
    println!("encoder: {}", m["backend"].as_str().unwrap_or("?"));
    println!("encode: {}", m["note"].as_str().unwrap_or(""));
    for f in m["files"].as_array().into_iter().flatten() {
        println!("movie {} ({} bytes)", f["path"].as_str().unwrap_or("?"), f["bytes"]);
    }
    Ok(())
}

/// Selects `cpu`, `gpu` (the best adapter) or `gpu:<n>` for the session; the engine falls back to the CPU with a
/// note when a GPU cannot render, and the still's report says which device drew it.
fn select_device(engine: &Engine, id: &str) -> Result<Option<String>, Failure> {
    if id != "cpu" && id != "gpu" && !id.strip_prefix("gpu:").is_some_and(|n| n.parse::<usize>().is_ok()) {
        return Err(Failure::Usage(format!("--device must be cpu, gpu or gpu:<n>, got \"{id}\"")));
    }
    let reply = run(engine, "render.set_device", json!({"id": id}))?;
    Ok(reply["note"].as_str().map(str::to_string))
}

fn devices(args: &[String]) -> Outcome {
    let p = parse(args, &["json"])?;
    if let Some(extra) = p.positional.first() {
        return Err(Failure::Usage(format!("devices takes no argument \"{extra}\"")));
    }
    let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
    let reply = run(&engine, "render.devices", json!({}))?;
    if p.flag("json") {
        println!("{}", serde_json::to_string_pretty(&reply).unwrap_or_default());
        return Ok(());
    }
    let current = reply["current"].as_str().unwrap_or("");
    println!("  {:<7} {:<4} {:<8} {:<9} name", "id", "kind", "backend", "rayquery");
    for d in reply["devices"].as_array().into_iter().flatten() {
        let id = d["id"].as_str().unwrap_or("");
        println!(
            "{} {:<7} {:<4} {:<8} {:<9} {}{}",
            if id == current { "*" } else { " " },
            id,
            d["kind"].as_str().unwrap_or(""),
            d["backend"].as_str().unwrap_or(""),
            if d["ray_query"] == true { "yes" } else { "no" },
            d["name"].as_str().unwrap_or(""),
            if d["available"] == true { String::new() } else { format!(" (unavailable: {})", d["reason"].as_str().unwrap_or("refused")) },
        );
    }
    if !reply["devices"].as_array().into_iter().flatten().any(|d| d["kind"] == "gpu") {
        println!("  no GPU adapter found: the CPU path tracer renders");
    }
    Ok(())
}

fn bench(args: &[String]) -> Outcome {
    let p = parse(args, &["samples", "width", "height", "threads", "json"])?;
    if let Some(extra) = p.positional.first() {
        return Err(Failure::Usage(format!("bench takes no argument \"{extra}\"")));
    }
    let samples: u32 = p.number("samples")?.unwrap_or(16).max(1);
    let width: u32 = p.number("width")?.unwrap_or(320).max(1);
    let height: u32 = p.number("height")?.unwrap_or(240).max(1);
    let threads: usize = p.number("threads")?.unwrap_or(0);
    let probe = Engine::with_options(EngineOptions { threaded: false, threads });
    let listed = run(&probe, "render.devices", json!({}))?;
    let tmp = std::env::temp_dir().join(format!("formshot-bench-{}.hdr", std::process::id()));
    let mut rows = Vec::new();
    let mut reference: Option<fsh_io::FloatPicture> = None;
    for d in listed["devices"].as_array().into_iter().flatten() {
        let id = d["id"].as_str().unwrap_or("").to_string();
        let mut row = json!({"device": id, "backend": d["backend"], "name": d["name"]});
        if d["available"] != true {
            row["note"] = json!(format!("unavailable: {}", d["reason"].as_str().unwrap_or("refused")));
            rows.push(row);
            continue;
        }
        let engine = Engine::with_options(EngineOptions { threaded: false, threads });
        load(&engine, "sample", &json!({}))?;
        let selected = select_device(&engine, &id)?;
        let opts = StillOptions {
            path: tmp.clone(),
            width: Some(width),
            height: Some(height),
            samples: Some(samples),
            seed: Some(1),
            threads: Some(threads),
            denoise: Some(false),
            ..StillOptions::default()
        };
        match engine.render_still(&opts, &mut |_, _| {}) {
            Ok(r) => {
                row["drew"] = json!(r.device);
                row["samples"] = json!(r.samples);
                row["build_seconds"] = json!(r.build_seconds);
                row["seconds"] = json!(r.seconds);
                row["msamples_per_second"] = json!(r.width as f64 * r.height as f64 * r.samples as f64 / r.seconds.max(1e-9) / 1.0e6);
                row["rays"] = json!(r.rays);
                row["mrays_per_second"] = json!(r.rays as f64 / r.seconds.max(1e-9) / 1.0e6);
                match std::fs::read(&tmp).ok().and_then(|b| fsh_io::read_hdr(&b).ok()) {
                    Some(pic) => match &reference {
                        Some(cpu) => {
                            if let Some(d) = mean_abs_difference(cpu, &pic) {
                                row["mad_vs_cpu"] = json!(d);
                            }
                        }
                        None if r.device == "cpu" => reference = Some(pic),
                        None => {}
                    },
                    None => row["note"] = json!("the rendered picture could not be read back"),
                }
                if let Some(n) = r.note.or(selected) {
                    row["note"] = json!(n);
                }
            }
            Err(e) => row["note"] = json!(format!("failed: {e}")),
        }
        rows.push(row);
    }
    let _ = std::fs::remove_file(&tmp);
    if p.flag("json") {
        let out = json!({"scene": "sample", "width": width, "height": height, "samples": samples, "rows": rows});
        println!("{}", serde_json::to_string_pretty(&out).unwrap_or_default());
        return Ok(());
    }
    println!("sample scene, {width}x{height}, {samples} samples per pixel, seed 1, no denoise; MAD is the mean absolute linear difference from the CPU picture");
    println!(
        "{:<7} {:<8} {:<7} {:>8} {:>9} {:>11} {:>10} {:>9} {:>9}  name",
        "device", "backend", "drew", "build s", "render s", "Msamples/s", "Mrays", "Mrays/s", "MAD"
    );
    for r in &rows {
        let f = |k: &str, prec: usize| r[k].as_f64().map(|v| format!("{v:.prec$}")).unwrap_or_else(|| "-".into());
        println!(
            "{:<7} {:<8} {:<7} {:>8} {:>9} {:>11} {:>10} {:>9} {:>9}  {}",
            r["device"].as_str().unwrap_or(""),
            r["backend"].as_str().unwrap_or(""),
            r["drew"].as_str().unwrap_or("-"),
            f("build_seconds", 2),
            f("seconds", 3),
            f("msamples_per_second", 2),
            r["rays"].as_f64().map(|v| format!("{:.2}", v / 1.0e6)).unwrap_or_else(|| "-".into()),
            f("mrays_per_second", 2),
            f("mad_vs_cpu", 5),
            r["name"].as_str().unwrap_or(""),
        );
    }
    for r in rows.iter().filter(|r| r["note"].is_string()) {
        println!("{}: {}", r["device"].as_str().unwrap_or(""), r["note"].as_str().unwrap_or(""));
    }
    Ok(())
}

fn mean_abs_difference(a: &fsh_io::FloatPicture, b: &fsh_io::FloatPicture) -> Option<f64> {
    if (a.width, a.height) != (b.width, b.height) || a.data.is_empty() {
        return None;
    }
    let (ca, cb) = (a.channels.max(3) as usize, b.channels.max(3) as usize);
    let pixels = (a.width as usize) * (a.height as usize);
    let mut sum = 0.0f64;
    for p in 0..pixels {
        for c in 0..3 {
            sum += (a.data[p * ca + c] as f64 - b.data[p * cb + c] as f64).abs();
        }
    }
    Some(sum / (pixels * 3) as f64)
}

fn print_probe(r: &Value) {
    println!("format:      {}", r["format"].as_str().unwrap_or(""));
    let declared = r["units_declared"].as_str().map(|u| format!("declared {u}")).unwrap_or_else(|| "not declared".into());
    let used = r["units_guess"].as_str().unwrap_or("");
    println!("units:       {declared}; auto import uses {used}{}", if r["unit_guessed"] == true { " (guessed from the size)" } else { "" });
    println!("up axis:     {}{}", r["up_axis"].as_str().unwrap_or(""), if r["up_axis_declared"] == true { " (declared)" } else { " (assumed)" });
    if !r["bounds"].is_null() {
        println!("file bounds: min {} max {} size {} (file units)", r["bounds"]["min"], r["bounds"]["max"], r["bounds"]["size"]);
        println!("size:        {} metres at {}", r["bounds"]["size_m"], r["units_guess"].as_str().unwrap_or(""));
    }
    println!(
        "contents:    {} triangles, {} meshes, {} nodes, {} materials, {} textures",
        r["triangles"], r["meshes"], r["nodes"], r["materials"], r["textures"]
    );
    for w in r["warnings"].as_array().into_iter().flatten() {
        println!("warning:     {}", w.as_str().unwrap_or(""));
    }
}

fn probe(args: &[String]) -> Outcome {
    let p = parse(args, &["json"])?;
    let [input] = p.positional.as_slice() else {
        return Err(Failure::Usage("probe needs <file>".into()));
    };
    let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
    let r = run(&engine, "import.probe", json!({"path": input}))?;
    if p.flag("json") {
        println!("{}", serde_json::to_string_pretty(&r).unwrap_or_default());
        return Ok(());
    }
    println!("file:        {} ({} bytes)", input, r["bytes"]);
    print_probe(&r);
    Ok(())
}

fn reimport(args: &[String]) -> Outcome {
    let p = parse(args, &["json"])?;
    let (input, output) = match p.positional.as_slice() {
        [i] => (i, i),
        [i, o] => (i, o),
        _ => return Err(Failure::Usage("reimport needs <project.fshot> [output.fshot]".into())),
    };
    if !is_project(input) || !is_project(output) {
        return Err(Failure::Usage("reimport reads and writes .fshot projects".into()));
    }
    let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
    load(&engine, input, &json!({}))?;
    let r = run(&engine, "file.reimport", json!({}))?;
    if r["change"] != "none" || output != input {
        run(&engine, "file.save", json!({"path": output}))?;
    }
    if p.flag("json") {
        println!("{}", serde_json::to_string_pretty(&r).unwrap_or_default());
        return Ok(());
    }
    for f in r["files"].as_array().into_iter().flatten() {
        match f["error"]["message"].as_str() {
            Some(e) => println!("{}: not read: {e}", f["path"].as_str().unwrap_or("")),
            None => println!(
                "{}: {} matched, {} added, {} hidden, {} reshaped",
                f["path"].as_str().unwrap_or(""),
                f["matched"],
                f["added"],
                f["hidden"],
                f["updated"]
            ),
        }
        for w in f["warnings"].as_array().into_iter().flatten() {
            println!("  warning: {}", w.as_str().unwrap_or(""));
        }
    }
    println!("{}", if r["change"] == "none" { format!("{input}: nothing changed") } else { format!("{output}: saved") });
    Ok(())
}

fn info(args: &[String]) -> Outcome {
    let p = parse(args, &with_import_options(&["json"]))?;
    let [input] = p.positional.as_slice() else {
        return Err(Failure::Usage("info needs <file>".into()));
    };
    let import = p.import_args()?;
    let path = Path::new(input);
    let bytes = std::fs::metadata(path).map_err(|e| Failure::Run(format!("{input}: {e}")))?.len();
    let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
    let mut out = json!({"file": input, "bytes": bytes});
    let ext = path.extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    if ext == "fshot" {
        if import.as_object().is_some_and(|o| !o.is_empty()) {
            eprintln!("formshot-engine: note: --units, --up, --floor, --center and --merge apply to model files only");
        }
        let (project, report) = files::load_file(path).map_err(|e| Failure::Run(e.to_string()))?;
        out["kind"] = json!("project");
        out["format_version"] = json!(report.version.to_string());
        out["writer"] = json!(report.writer);
        out["warnings"] = json!(report.warnings);
        out["embedded_textures"] = json!(project.textures.len());
        out["preview"] = json!(project.preview_png.is_some());
        engine.set_document(project.document, Some(path.to_path_buf()));
    } else {
        out["probe"] = run(&engine, "import.probe", json!({"path": input}))?;
        let start = Instant::now();
        let reply = load(&engine, input, &import)?;
        out["kind"] = json!("model");
        out["format"] = out["probe"]["format"].clone();
        out["import"] = reply["import"]["report"].clone();
        out["import_options"] = reply["import"]["options"].clone();
        out["import_seconds"] = json!(start.elapsed().as_secs_f64());
    }
    let s = run(&engine, "scene.summary", json!({}))?;
    out["title"] = s["document"]["title"].clone();
    out["counts"] = s["counts"].clone();
    out["bounds"] = s["bounds"].clone();
    out["cameras"] = json!(s["cameras"].as_array().map(|a| a.len()).unwrap_or(0));
    out["environment"] = s["environment"]["source"].clone();
    out["render"] = s["render"].clone();
    out["materials"] = Value::Array(
        s["materials"].as_array().map(|a| a.iter().map(|m| m["name"].clone()).collect()).unwrap_or_default(),
    );
    if p.flag("json") {
        println!("{}", serde_json::to_string_pretty(&out).unwrap_or_default());
        return Ok(());
    }
    println!("file:        {} ({} bytes)", input, bytes);
    println!("kind:        {}", out["kind"].as_str().unwrap_or(""));
    if let Some(v) = out["format_version"].as_str() {
        println!("format:      formshot.project {v}, written by {}", out["writer"]);
    }
    println!("title:       {}", out["title"].as_str().unwrap_or(""));
    let c = &out["counts"];
    println!("nodes:       {} ({} parts)", c["nodes"], c["parts"]);
    println!("meshes:      {} ({} triangles visible)", c["meshes"], c["triangles"]);
    println!("materials:   {} {}", c["materials"], out["materials"]);
    println!("cameras:     {}", out["cameras"]);
    println!("environment: {}", out["environment"].as_str().unwrap_or(""));
    println!("render:      {}x{}, {} samples", out["render"]["width"], out["render"]["height"], out["render"]["samples"]);
    if !out["bounds"].is_null() {
        println!("bounds:      min {} max {} (metres)", out["bounds"]["min"], out["bounds"]["max"]);
    }
    if out["kind"] == "model" {
        let r = &out["import"];
        println!(
            "import:      unit {}{}, up {}, welded {}, instances {}, dropped {}",
            r["unit"].as_str().unwrap_or(""),
            if r["unit_guessed"] == true { " (guessed)" } else { "" },
            r["up_axis"].as_str().unwrap_or(""),
            r["vertices_welded"],
            r["instances_found"],
            r["triangles_dropped"]
        );
        let o = &out["import_options"];
        println!(
            "options:     units {}, up {}, floor {}, center {}, merge {}",
            o["units"].as_str().unwrap_or(""),
            o["up_axis"].as_str().unwrap_or(""),
            o["stand_on_floor"],
            o["center"],
            o["merge"]
        );
        println!("the file as read (import.probe):");
        print_probe(&out["probe"]);
    }
    if let Some(ws) = out["warnings"].as_array().or(out["import"]["warnings"].as_array()) {
        for w in ws {
            println!("warning:     {}", w.as_str().unwrap_or(""));
        }
    }
    Ok(())
}

fn convert(args: &[String]) -> Outcome {
    let p = parse(args, IMPORT_OPTIONS)?;
    let [input, output] = p.positional.as_slice() else {
        return Err(Failure::Usage("convert needs <input> and <output>".into()));
    };
    let import = p.import_args()?;
    let engine = Engine::with_options(EngineOptions { threaded: false, threads: 0 });
    load(&engine, input, &import)?;
    let ext = Path::new(output).extension().and_then(|e| e.to_str()).map(str::to_ascii_lowercase).unwrap_or_default();
    let reply = match ext.as_str() {
        "fshot" => run(&engine, "file.save", json!({"path": output}))?,
        "glb" => run(&engine, "file.export_model", json!({"path": output}))?,
        other => return Err(Failure::Usage(format!("convert writes .fshot or .glb, not \".{other}\""))),
    };
    println!("{} ({} bytes)", output, reply["bytes"]);
    Ok(())
}

fn reply_line(out: &mut impl Write, v: &Value) -> bool {
    writeln!(out, "{v}").and_then(|_| out.flush()).is_ok()
}

fn dispatch(args: &[String]) -> Outcome {
    let p = parse(args, &["journal"])?;
    if let Some(extra) = p.positional.first() {
        return Err(Failure::Usage(format!("dispatch takes no argument \"{extra}\"")));
    }
    let engine = Engine::new();
    let journal = p.value("journal").map(PathBuf::from).or_else(|| std::env::var_os(JOURNAL_ENV).filter(|v| !v.is_empty()).map(PathBuf::from));
    if let Some(root) = journal {
        if let Err(e) = engine.set_journal_root(Some(root)) {
            eprintln!("formshot-engine: warning: {e}");
        }
    }
    let stdin = std::io::stdin();
    let stdout = std::io::stdout();
    let mut out = stdout.lock();
    for line in stdin.lock().lines() {
        let line = match line {
            Ok(l) => l,
            Err(e) => return Err(Failure::Run(format!("stdin: {e}"))),
        };
        if line.trim().is_empty() {
            continue;
        }
        let req: Value = match serde_json::from_str(&line) {
            Ok(v) => v,
            Err(e) => {
                let error = json!({"message": format!("request is not JSON: {e}"), "code": "invalid_request"});
                if !reply_line(&mut out, &json!({"id": null, "error": error, "meta": engine.reply_meta()})) {
                    return Ok(());
                }
                continue;
            }
        };
        let id = req.get("id").cloned().unwrap_or(Value::Null);
        let mut reply = match req.get("name").and_then(Value::as_str) {
            None => json!({"id": id, "error": {"message": "request needs a name", "code": "invalid_request"}}),
            Some(name) => {
                let args = match req.get("args") {
                    None | Some(Value::Null) => json!({}),
                    Some(Value::String(s)) => serde_json::from_str(s).unwrap_or(Value::String(s.clone())),
                    Some(v) => v.clone(),
                };
                match engine.dispatch_value(name, args) {
                    Ok(result) => json!({"id": id, "result": result}),
                    Err(e) => json!({"id": id, "error": {"message": e.to_string(), "code": e.code()}}),
                }
            }
        };
        reply["meta"] = engine.reply_meta();
        if !reply_line(&mut out, &reply) {
            return Ok(());
        }
    }
    Ok(())
}
