use core::fmt;
use fsh_core::{CoreError, MaterialKey, MeshKey, NodeId, TextureKey};

/// Errors raised by the document layer.
#[derive(Clone, Debug, PartialEq)]
pub enum SceneError {
    /// No node has this id.
    UnknownNode(NodeId),
    /// No mesh has this key.
    UnknownMesh(MeshKey),
    /// No material has this key.
    UnknownMaterial(MaterialKey),
    /// No texture has this key.
    UnknownTexture(TextureKey),
    /// No camera at this index.
    UnknownCamera(usize),
    /// The command name is not in the catalogue.
    UnknownCommand(String),
    /// The node or one of its ancestors is locked.
    Locked(NodeId),
    /// Moving the node under this parent would put it inside itself.
    Cycle { node: NodeId, parent: NodeId },
    /// A key given for a new object is already used, is zero, or was issued before.
    KeyNotFresh(u64),
    /// A mesh is still referenced by parts.
    MeshInUse { mesh: MeshKey, parts: usize },
    /// The last camera cannot be removed.
    LastCamera,
    /// A field holds a value outside its allowed range.
    InvalidValue { field: String, reason: String },
    /// Mesh data is inconsistent.
    InvalidMesh(String),
    /// The stored document is inconsistent.
    InvalidDocument(String),
    /// Arguments did not match the command's schema.
    InvalidArguments(String),
    /// The node kind does not support this operation.
    WrongKind { node: NodeId, expected: &'static str },
    /// Nothing to undo.
    NothingToUndo,
    /// Nothing to redo.
    NothingToRedo,
    /// Undo and redo are refused while a group is open.
    GroupOpen,
    /// No history group is open.
    NoOpenGroup,
    /// Error from fsh-core.
    Core(CoreError),
}

impl SceneError {
    /// Stable machine code for the error kind.
    pub fn code(&self) -> &'static str {
        match self {
            Self::UnknownNode(_) => "unknown_node",
            Self::UnknownMesh(_) => "unknown_mesh",
            Self::UnknownMaterial(_) => "unknown_material",
            Self::UnknownTexture(_) => "unknown_texture",
            Self::UnknownCamera(_) => "unknown_camera",
            Self::UnknownCommand(_) => "unknown_command",
            Self::Locked(_) => "locked",
            Self::Cycle { .. } => "cycle",
            Self::KeyNotFresh(_) => "key_not_fresh",
            Self::MeshInUse { .. } => "mesh_in_use",
            Self::LastCamera => "last_camera",
            Self::InvalidValue { .. } => "invalid_value",
            Self::InvalidMesh(_) => "invalid_mesh",
            Self::InvalidDocument(_) => "invalid_document",
            Self::InvalidArguments(_) => "invalid_arguments",
            Self::WrongKind { .. } => "wrong_kind",
            Self::NothingToUndo => "nothing_to_undo",
            Self::NothingToRedo => "nothing_to_redo",
            Self::GroupOpen => "group_open",
            Self::NoOpenGroup => "no_open_group",
            Self::Core(_) => "core",
        }
    }

    pub(crate) fn value(field: impl Into<String>, reason: impl Into<String>) -> Self {
        Self::InvalidValue { field: field.into(), reason: reason.into() }
    }
}

impl fmt::Display for SceneError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::UnknownNode(id) => write!(f, "no node with id {id}"),
            Self::UnknownMesh(k) => write!(f, "no mesh with key {k}"),
            Self::UnknownMaterial(k) => write!(f, "no material with key {k}"),
            Self::UnknownTexture(k) => write!(f, "no texture with key {k}"),
            Self::UnknownCamera(i) => write!(f, "no camera at index {i}"),
            Self::UnknownCommand(n) => write!(f, "unknown command {n:?}"),
            Self::Locked(id) => write!(f, "node {id} is locked (or sits inside a locked group)"),
            Self::Cycle { node, parent } => write!(f, "node {node} cannot be moved under {parent}, which is inside it"),
            Self::KeyNotFresh(k) => write!(f, "key {k} cannot be used for a new object: it is zero, in use or was issued before"),
            Self::MeshInUse { mesh, parts } => write!(f, "mesh {mesh} is still used by {parts} part(s)"),
            Self::LastCamera => write!(f, "the document must keep at least one camera"),
            Self::InvalidValue { field, reason } => write!(f, "invalid {field}: {reason}"),
            Self::InvalidMesh(m) => write!(f, "invalid mesh: {m}"),
            Self::InvalidDocument(m) => write!(f, "invalid document: {m}"),
            Self::InvalidArguments(m) => write!(f, "invalid arguments: {m}"),
            Self::WrongKind { node, expected } => write!(f, "node {node} is not a {expected}"),
            Self::NothingToUndo => write!(f, "nothing to undo"),
            Self::NothingToRedo => write!(f, "nothing to redo"),
            Self::GroupOpen => write!(f, "close the open history group first"),
            Self::NoOpenGroup => write!(f, "no history group is open"),
            Self::Core(e) => write!(f, "{e}"),
        }
    }
}

impl std::error::Error for SceneError {}

impl From<CoreError> for SceneError {
    fn from(e: CoreError) -> Self {
        Self::Core(e)
    }
}

/// Result with `SceneError`.
pub type Result<T> = core::result::Result<T, SceneError>;

pub(crate) fn finite(field: &str, v: f32) -> Result<()> {
    if v.is_finite() {
        Ok(())
    } else {
        Err(SceneError::value(field, "must be a finite number"))
    }
}

pub(crate) fn range(field: &str, v: f32, lo: f32, hi: f32) -> Result<()> {
    if v.is_finite() && v >= lo && v <= hi {
        Ok(())
    } else {
        Err(SceneError::value(field, format!("{v} is outside {lo}..{hi}")))
    }
}

pub(crate) fn positive(field: &str, v: f32) -> Result<()> {
    if v.is_finite() && v > 0.0 {
        Ok(())
    } else {
        Err(SceneError::value(field, format!("{v} must be greater than zero")))
    }
}

pub(crate) fn non_negative(field: &str, v: f32) -> Result<()> {
    if v.is_finite() && v >= 0.0 {
        Ok(())
    } else {
        Err(SceneError::value(field, format!("{v} must be zero or more")))
    }
}
