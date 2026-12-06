use fsh_commands::{catalogue_value, Engine, EngineOptions, ALIASES};
use serde_json::{json, Value};
use std::collections::BTreeSet;
use std::path::PathBuf;
use std::sync::atomic::{AtomicU64, Ordering};

static NEXT: AtomicU64 = AtomicU64::new(0);

fn scratch(what: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("fsh-engine-contract-{}-{}-{}", std::process::id(), what, NEXT.fetch_add(1, Ordering::SeqCst)));
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

fn engine(template: &str) -> Engine {
    let e = Engine::with_options(EngineOptions { threaded: false, ..EngineOptions::default() });
    e.dispatch_value("file.new", json!({"template": template})).unwrap();
    e
}

fn run(e: &Engine, name: &str, args: Value) -> Value {
    e.dispatch_value(name, args.clone()).unwrap_or_else(|err| panic!("{name} {args} failed: {err}"))
}

fn parts(e: &Engine) -> Vec<i64> {
    let summary = run(e, "scene.summary", json!({}));
    let id = |n: &Value| n["id"].as_i64().or_else(|| n["id"].as_str().and_then(|s| s.parse().ok())).expect("node id");
    summary["nodes"].as_array().unwrap().iter().filter(|n| n["kind"] == "part").map(id).collect()
}

/// The document as text without its key counter. Undo does not hand a key back (`next_key` only grows, so a
/// key that once named something never names something else); everything else must match exactly.
fn content(doc: &fsh_commands::files::Document) -> String {
    let text = format!("{doc:?}");
    let mut out = String::with_capacity(text.len());
    let mut rest = text.as_str();
    while let Some(at) = rest.find("next_key: ") {
        out.push_str(&rest[..at]);
        rest = rest[at + "next_key: ".len()..].trim_start_matches(|c: char| c.is_ascii_digit());
    }
    out.push_str(rest);
    out
}

fn commands() -> Vec<Value> {
    catalogue_value()["commands"].as_array().unwrap().clone()
}

fn hint(c: &Value, key: &str) -> bool {
    c["annotations"][key].as_bool().unwrap_or_else(|| panic!("{} has no boolean {key}", c["name"]))
}

#[test]
fn every_command_is_named_once_with_a_closed_object_schema_and_four_hints() {
    let mut seen = BTreeSet::new();
    for c in commands() {
        let name = c["name"].as_str().unwrap().to_string();
        assert!(seen.insert(name.clone()), "{name} is in the catalogue twice");
        assert_eq!(c["inputSchema"]["type"], "object", "{name} has no object schema");
        for key in ["readOnlyHint", "destructiveHint", "idempotentHint", "openWorldHint"] {
            hint(&c, key);
        }
        assert!(!hint(&c, "openWorldHint"), "{name} claims to reach outside this computer");
        if hint(&c, "readOnlyHint") {
            assert!(!hint(&c, "destructiveHint"), "{name} is read-only and destructive");
            assert_eq!(c["mutates"], false, "{name} is read-only but mutates the document");
        }
    }
    assert!(seen.len() > 200, "the catalogue lost commands: {}", seen.len());
}

#[test]
fn what_undo_cannot_take_back_is_marked_destructive_and_document_edits_are_not() {
    let by_name: std::collections::BTreeMap<String, Value> = commands().into_iter().map(|c| (c["name"].as_str().unwrap().to_string(), c)).collect();
    for name in ["file.open", "file.new", "file.close", "file.save", "document.save", "render.still", "export.model", "render.queue_add", "farm.token", "video.encode"] {
        let c = by_name.get(name).unwrap_or_else(|| panic!("{name} is missing"));
        assert!(hint(c, "destructiveHint"), "{name} writes files or replaces the document but is not destructive");
    }
    for name in ["scene.rename", "scene.remove", "material.set_params", "camera.set", "environment.set", "selection.set", "history.undo"] {
        assert!(!hint(&by_name[name], "destructiveHint"), "{name} is one undo step yet marked destructive");
    }
}

#[test]
fn every_alias_reaches_a_real_command() {
    let names: BTreeSet<String> = commands().iter().map(|c| c["name"].as_str().unwrap().to_string()).collect();
    for alias in ALIASES {
        assert!(names.contains(alias.target), "alias {} points at {}, which is not a command", alias.name, alias.target);
        assert!(names.contains(alias.name), "alias {} is not listed in the catalogue", alias.name);
    }
}

#[test]
fn unknown_commands_and_bad_arguments_are_errors_not_panics_and_change_nothing() {
    let e = engine("spheres");
    let before = (e.document(), e.revisions());
    assert_eq!(e.dispatch_value("scene.explode", json!({})).unwrap_err().code(), "unknown_command");
    assert!(e.dispatch_value("scene.rename", json!([1, 2])).is_err());
    assert!(e.dispatch_value("scene.rename", json!({"id": 99_999, "name": "x"})).is_err());
    assert!(e.dispatch_value("scene.rename", json!({"id": "lid", "name": 4})).is_err());
    assert!(e.dispatch_value("scene.set_transform", json!({"id": parts(&e)[0], "transform": {"scale": [1.0, 0.0, 1.0]}})).is_err());
    assert!(e.dispatch("scene.summary", "{not json").is_err());
    assert_eq!((e.document(), e.revisions()), before);
}

/// Read-only commands that render pictures or start programs; they are read-only but slow, and are covered elsewhere.
const SLOW: &[&str] = &["render.frame", "library.thumbnail", "library.thumbnails", "template.preview", "graph.preview", "material.preview_maps", "video.ffmpeg"];

#[test]
fn read_only_commands_never_change_the_document_or_its_revisions() {
    let e = engine("spheres");
    let first = parts(&e)[0];
    for c in commands() {
        let name = c["name"].as_str().unwrap();
        if !hint(&c, "readOnlyHint") || SLOW.contains(&name) {
            continue;
        }
        for args in [json!({}), json!({"id": first, "key": 1, "ids": [first]})] {
            let before = (e.document(), e.revisions());
            let _ = e.dispatch_value(name, args.clone());
            assert!(e.document() == before.0, "read-only {name} {args} changed the document");
            assert_eq!(e.revisions(), before.1, "read-only {name} {args} moved the revisions");
        }
    }
}

#[test]
fn undo_walks_back_through_every_state_exactly_and_redo_walks_forward_again() {
    let e = engine("spheres");
    let ids = parts(&e);
    let (a, b) = (ids[0], ids[1]);
    let steps: Vec<(&str, Value)> = vec![
        ("scene.rename", json!({"id": a, "name": "Lid"})),
        ("scene.set_transform", json!({"id": a, "transform": {"translation": [0.25, 0.5, -1.0], "rotation": [0.0, 0.38268343, 0.0, 0.9238795], "scale": [1.0, 2.0, 1.0]}})),
        ("material.create", json!({"name": "Probe red", "type": "plastic"})),
        ("scene.set_part_colour", json!({"ids": [a, b], "colour": [0.8, 0.1, 0.05]})),
        ("camera.add", json!({"activate": true})),
        ("scene.duplicate", json!({"ids": [b]})),
        ("scene.remove", json!({"ids": [a]})),
        ("scene.add_light", json!({"name": "Rim"})),
    ];
    let mut states = vec![e.document()];
    for (name, args) in &steps {
        run(&e, name, args.clone());
        let now = e.document();
        assert!(now != *states.last().unwrap(), "{name} changed nothing, so it proves nothing");
        states.push(now);
    }
    for at in (0..steps.len()).rev() {
        run(&e, "history.undo", json!({}));
        assert_eq!(content(&e.document()), content(&states[at]), "undo of {} did not restore the state before it", steps[at].0);
    }
    let _ = e.dispatch_value("history.undo", json!({}));
    assert_eq!(content(&e.document()), content(&states[0]), "undo past the start changed the document");
    for at in 1..=steps.len() {
        run(&e, "history.redo", json!({}));
        assert_eq!(content(&e.document()), content(&states[at]), "redo of {} did not restore the state after it", steps[at - 1].0);
    }
}

#[test]
fn a_new_change_after_undo_drops_the_redo_branch() {
    let e = engine("spheres");
    let a = parts(&e)[0];
    run(&e, "scene.rename", json!({"id": a, "name": "First"}));
    run(&e, "history.undo", json!({}));
    run(&e, "scene.rename", json!({"id": a, "name": "Second"}));
    let now = e.document();
    let _ = e.dispatch_value("history.redo", json!({}));
    assert!(e.document() == now, "redo brought back a change from an abandoned branch");
}

#[test]
fn a_group_is_one_undo_step_and_an_abandoned_group_leaves_nothing_behind() {
    let e = engine("spheres");
    let ids = parts(&e);
    let start = e.document();
    run(&e, "history.begin_group", json!({"label": "Dress"}));
    run(&e, "scene.rename", json!({"id": ids[0], "name": "Body"}));
    run(&e, "scene.set_part_colour", json!({"ids": [ids[1]], "colour": [0.1, 0.2, 0.9]}));
    run(&e, "scene.add_light", json!({"name": "Key"}));
    run(&e, "history.end_group", json!({}));
    let grouped = e.document();
    run(&e, "history.undo", json!({}));
    assert_eq!(content(&e.document()), content(&start), "one undo did not take back the whole group");
    run(&e, "history.redo", json!({}));
    assert_eq!(content(&e.document()), content(&grouped), "one redo did not bring back the whole group");

    run(&e, "history.begin_group", json!({"label": "Half done"}));
    run(&e, "scene.rename", json!({"id": ids[1], "name": "Cap"}));
    run(&e, "scene.remove", json!({"ids": [ids[0]]}));
    run(&e, "history.abandon_group", json!({}));
    assert_eq!(content(&e.document()), content(&grouped), "abandoning a group did not revert what ran inside it");
    run(&e, "history.undo", json!({}));
    assert_eq!(content(&e.document()), content(&start), "the abandoned group left an undo step behind");
}

#[test]
fn a_saved_project_opens_as_the_same_document() {
    let e = engine("spheres");
    let ids = parts(&e);
    run(&e, "scene.rename", json!({"id": ids[0], "name": "Saved name"}));
    run(&e, "scene.set_part_colour", json!({"ids": [ids[1]], "colour": [0.9, 0.4, 0.1]}));
    run(&e, "camera.add", json!({"activate": true}));
    run(&e, "scene.add_light", json!({"name": "Fill"}));
    let path = scratch("roundtrip").join("probe.fshot");
    run(&e, "file.save", json!({"path": path.to_str().unwrap()}));
    let saved = e.document();

    let other = engine("empty");
    run(&other, "file.open", json!({"path": path.to_str().unwrap()}));
    assert!(other.document() == saved, "the reopened project differs from the saved document");
    let summary = run(&other, "scene.summary", json!({}));
    assert_eq!(summary["can_undo"], false, "an opened project carries undo steps from another session");
}

#[test]
fn a_damaged_project_is_refused_and_the_open_document_survives() {
    let e = engine("spheres");
    let path = scratch("damaged").join("good.fshot");
    run(&e, "file.save", json!({"path": path.to_str().unwrap()}));
    let bytes = std::fs::read(&path).unwrap();
    let keep = e.document();
    let folder = path.parent().unwrap();
    let cases: Vec<(&str, Vec<u8>)> = vec![
        ("truncated", bytes[..bytes.len() / 2].to_vec()),
        ("empty", Vec::new()),
        ("not a project", b"PK\x03\x04 this is not a project".to_vec()),
        ("flipped", {
            let mut b = bytes.clone();
            let (mid, len) = (b.len() / 2, b.len());
            for x in &mut b[mid..mid + 64.min(len - mid)] {
                *x ^= 0xA5;
            }
            b
        }),
    ];
    for (what, data) in cases {
        let bad = folder.join(format!("{}.fshot", what.replace(' ', "-")));
        std::fs::write(&bad, data).unwrap();
        assert!(e.dispatch_value("file.open", json!({"path": bad.to_str().unwrap()})).is_err(), "a {what} project opened");
        assert!(e.document() == keep, "a failed open of a {what} project changed the open document");
    }
    assert!(e.dispatch_value("file.open", json!({"path": folder.join("missing.fshot").to_str().unwrap()})).is_err());
}

#[test]
fn render_name_templates_cannot_leave_their_folder() {
    let e = engine("spheres");
    let folder = scratch("templates");
    let inside = folder.join("inside");
    std::fs::create_dir_all(&inside).unwrap();
    let base = json!({"folder": inside.to_str().unwrap(), "format": "png", "width": 16, "height": 16, "samples": 1});
    for name in ["../escaped", "..", "a/b", "/etc/escaped", "sub\\..\\..\\escaped"] {
        let mut args = base.clone();
        args["name"] = json!(name);
        let refused = e.dispatch_value("render.queue_add", args);
        assert!(refused.is_err(), "render.queue_add took the name template {name:?}");
        assert_eq!(refused.unwrap_err().code(), "invalid_arguments");
    }
    let listed = run(&e, "render.queue_list", json!({}));
    assert_eq!(listed["jobs"].as_array().map(Vec::len), Some(0), "a refused job was queued anyway");
}

#[test]
fn a_cpu_still_is_finite_lit_the_size_asked_and_the_same_for_the_same_seed() {
    let e = engine("spheres");
    let folder = scratch("still");
    let mut pictures = Vec::new();
    for n in 0..2 {
        let path = folder.join(format!("still-{n}.hdr"));
        let out = run(&e, "render.still", json!({"path": path.to_str().unwrap(), "width": 48, "height": 32, "samples": 4, "seed": 7, "threads": 1}));
        assert!(path.is_file(), "render.still answered {out} but wrote no file");
        pictures.push(std::fs::read(&path).unwrap());
    }
    assert_eq!(pictures[0], pictures[1], "two renders with the same seed differ");
    let png = folder.join("still.png");
    run(&e, "render.still", json!({"path": png.to_str().unwrap(), "width": 48, "height": 32, "samples": 4, "seed": 7}));
    let bytes = std::fs::read(&png).unwrap();
    assert_eq!(&bytes[..8], b"\x89PNG\r\n\x1a\n");
    let width = u32::from_be_bytes(bytes[16..20].try_into().unwrap());
    let height = u32::from_be_bytes(bytes[20..24].try_into().unwrap());
    assert_eq!((width, height), (48, 32));
    let hdr = String::from_utf8_lossy(&pictures[0]);
    assert!(hdr.starts_with("#?RADIANCE") || hdr.starts_with("#?RGBE"), "not a Radiance picture");
    let data_at = pictures[0].windows(2).position(|w| w == b"\n\n").expect("header end") + 2;
    let body = &pictures[0][data_at..];
    let body = &body[body.iter().position(|&c| c == b'\n').unwrap() + 1..];
    assert!(body.iter().any(|&v| v != 0), "the picture is black");
}
