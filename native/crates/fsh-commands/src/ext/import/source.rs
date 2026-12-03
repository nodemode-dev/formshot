use fsh_core::NodeId;
use fsh_scene::{Command, Document, Node};
use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

/// Absolute path of the file a node came from.
pub(crate) const PATH: &str = "source.path";
/// The node's path inside that file: names from the file's top joined by `/`; empty for a group the import made
/// to hold the whole file.
pub(crate) const NODE: &str = "source.node";
/// Set on a node a re-import hid because its file no longer has it; cleared when it comes back.
pub(crate) const MISSING: &str = "source.missing";
/// The geometry options the import used (JSON), kept on the import's top nodes so a re-import reads alike.
pub(crate) const OPTIONS: &str = "source.options";

/// The absolute form of `path` (canonical when the file exists).
pub(crate) fn absolute(path: &Path) -> PathBuf {
    std::fs::canonicalize(path).unwrap_or_else(|_| std::env::current_dir().map(|d| d.join(path)).unwrap_or_else(|_| path.to_path_buf()))
}

pub(crate) fn join(parent: &str, name: &str) -> String {
    if parent.is_empty() {
        name.to_string()
    } else {
        format!("{parent}/{name}")
    }
}

/// Writes `source.path` and `source.node` on every node of an import payload; `whole` lists the groups that hold
/// the whole file (their path is empty). `options` goes on the top nodes when given.
pub(crate) fn annotate(cmd: &mut Command, path: &Path, whole: &[NodeId], options: Option<&str>) {
    let Command::Import(imp) = cmd else { return };
    let file = absolute(path).to_string_lossy().into_owned();
    let mut paths: BTreeMap<NodeId, String> = BTreeMap::new();
    for n in imp.payload.nodes.iter_mut() {
        let inside = if whole.contains(&n.id) {
            String::new()
        } else {
            let parent = n.node.parent.and_then(|p| paths.get(&p)).map(String::as_str).unwrap_or("");
            join(parent, &n.node.name)
        };
        paths.insert(n.id, inside.clone());
        n.node.metadata.insert(PATH.to_string(), file.clone());
        n.node.metadata.insert(NODE.to_string(), inside);
        if let Some(o) = options.filter(|_| n.node.parent.is_none()) {
            n.node.metadata.insert(OPTIONS.to_string(), o.to_string());
        }
    }
}

pub(crate) fn source_path(n: &Node) -> Option<&str> {
    n.metadata.get(PATH).map(String::as_str)
}

pub(crate) fn source_node(n: &Node) -> &str {
    n.metadata.get(NODE).map(String::as_str).unwrap_or("")
}

/// The name a node had in its file: the last part of `source.node`.
pub(crate) fn file_name(n: &Node) -> &str {
    let p = source_node(n);
    p.rsplit('/').next().unwrap_or(p)
}

/// The top node of the import that made `id`: its highest ancestor from the same file.
pub(crate) fn import_top(doc: &Document, id: NodeId) -> Option<NodeId> {
    let file = source_path(doc.node(id)?)?;
    let mut top = id;
    while let Some(p) = doc.node(top).and_then(|n| n.parent) {
        if doc.node(p).and_then(source_path) != Some(file) {
            break;
        }
        top = p;
    }
    Some(top)
}
