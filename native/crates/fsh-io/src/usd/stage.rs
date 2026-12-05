//! A neutral USD layer: prims, attributes, relationships and metadata, independent of the text (usda) and binary
//! crate (usdc) forms. Both serializers read and write this model, so export builds one stage and import reads one.

/// How a prim is specified.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub enum Specifier {
    /// `def`.
    #[default]
    Def,
    /// `over`.
    Over,
    /// `class`.
    Class,
}

/// An attribute or metadata value. Array variants keep USD's element types; the attribute's `type_name` carries the
/// role (`point3f[]`, `normal3f[]`, `color3f`, `texCoord2f[]`, `asset`).
#[derive(Clone, Debug, PartialEq)]
pub enum Value {
    /// `bool`.
    Bool(bool),
    /// `int`.
    Int(i32),
    /// `int64`.
    Int64(i64),
    /// `uint`.
    UInt(u32),
    /// `half`, kept as f32.
    Half(f32),
    /// `float`.
    Float(f32),
    /// `double`.
    Double(f64),
    /// `string`.
    String(String),
    /// `token`.
    Token(String),
    /// `asset`, the path as written.
    Asset(String),
    /// `float2`, `texCoord2f`.
    Float2([f32; 2]),
    /// `float3`, `color3f`, `point3f`, `normal3f`, `vector3f`.
    Float3([f32; 3]),
    /// `float4`, `color4f`, `quatf` (i, j, k, real).
    Float4([f32; 4]),
    /// `double3`, `point3d`.
    Double3([f64; 3]),
    /// `matrix4d`, row major as USD writes it.
    Matrix4d([f64; 16]),
    /// `int[]`.
    IntArray(Vec<i32>),
    /// `float[]`.
    FloatArray(Vec<f32>),
    /// `double[]`.
    DoubleArray(Vec<f64>),
    /// `float2[]`, `texCoord2f[]`.
    Float2Array(Vec<[f32; 2]>),
    /// `float3[]`, `point3f[]`, `normal3f[]`, `color3f[]`, `vector3f[]`.
    Float3Array(Vec<[f32; 3]>),
    /// `float4[]`, `color4f[]`, `quatf[]`.
    Float4Array(Vec<[f32; 4]>),
    /// `matrix4d[]`, each row major.
    Matrix4dArray(Vec<[f64; 16]>),
    /// `token[]`.
    TokenArray(Vec<String>),
    /// `string[]`.
    StringArray(Vec<String>),
    /// `asset[]`.
    AssetArray(Vec<String>),
    /// A dictionary (metadata such as `customData` and `assetInfo`).
    Dictionary(Vec<(String, Value)>),
    /// A path (metadata such as `defaultPrim` is a token; `references` and `inherits` hold paths).
    Path(String),
    /// A list of paths (`references`, `inherits`, `specializes`), each with an optional asset before it.
    References(Vec<Reference>),
}

/// One reference: an asset path (empty for the same layer) and a prim path in it (empty for its default prim).
#[derive(Clone, Debug, Default, PartialEq, Eq)]
pub struct Reference {
    /// Asset path; empty refers to this layer.
    pub asset: String,
    /// Prim path; empty refers to the default prim.
    pub prim: String,
}

/// What a property is.
#[derive(Clone, Debug, PartialEq)]
pub enum PropertyKind {
    /// An attribute.
    Attribute {
        /// USD type name with its role, such as `point3f[]` or `color3f`.
        type_name: String,
        /// Default value; `None` declares the attribute without a value.
        value: Option<Value>,
        /// Time samples as (time code, value), in time order; empty for none.
        samples: Vec<(f64, Value)>,
        /// Paths of the attributes it connects to (shader inputs and outputs).
        connections: Vec<String>,
        /// `uniform` variability.
        uniform: bool,
        /// `custom`.
        custom: bool,
    },
    /// A relationship and its targets (such as `material:binding`).
    Relationship {
        /// Target paths.
        targets: Vec<String>,
    },
}

/// A named property of a prim, with its metadata (such as `interpolation` and `elementSize`).
#[derive(Clone, Debug, PartialEq)]
pub struct Property {
    /// Name with namespaces, such as `primvars:st` or `inputs:diffuseColor`.
    pub name: String,
    /// Attribute or relationship.
    pub kind: PropertyKind,
    /// Field metadata as (name, value).
    pub metadata: Vec<(String, Value)>,
}

/// A prim and its children.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Prim {
    /// `def`, `over` or `class`.
    pub specifier: Specifier,
    /// Schema type name, such as `Xform`, `Mesh`, `Material`, `Shader`; empty for a typeless prim.
    pub type_name: String,
    /// Prim name (a valid identifier).
    pub name: String,
    /// Prim metadata as (name, value), such as `kind`, `instanceable`, `references`, `apiSchemas`.
    pub metadata: Vec<(String, Value)>,
    /// Properties in authored order.
    pub properties: Vec<Property>,
    /// Child prims in authored order.
    pub children: Vec<Prim>,
}

/// One layer.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Stage {
    /// Layer metadata as (name, value), such as `defaultPrim`, `upAxis`, `metersPerUnit`, `doc`.
    pub metadata: Vec<(String, Value)>,
    /// Root prims in authored order.
    pub roots: Vec<Prim>,
}

impl Stage {
    /// A layer metadata value by name.
    pub fn meta(&self, name: &str) -> Option<&Value> {
        self.metadata.iter().find(|(n, _)| n == name).map(|(_, v)| v)
    }
}

impl Prim {
    /// A prim of a type with a name.
    pub fn new(type_name: impl Into<String>, name: impl Into<String>) -> Self {
        Self { type_name: type_name.into(), name: name.into(), ..Self::default() }
    }

    /// A property by name.
    pub fn property(&self, name: &str) -> Option<&Property> {
        self.properties.iter().find(|p| p.name == name)
    }

    /// The default value of an attribute by name.
    pub fn value(&self, name: &str) -> Option<&Value> {
        match &self.property(name)?.kind {
            PropertyKind::Attribute { value, .. } => value.as_ref(),
            PropertyKind::Relationship { .. } => None,
        }
    }

    /// A prim metadata value by name.
    pub fn meta(&self, name: &str) -> Option<&Value> {
        self.metadata.iter().find(|(n, _)| n == name).map(|(_, v)| v)
    }
}
