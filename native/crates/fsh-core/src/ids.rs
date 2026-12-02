/// Common surface of the typed 32-bit render ids.
pub trait RenderId: Copy + Eq + core::hash::Hash + core::fmt::Debug {
    /// The all-ones sentinel.
    const INVALID: Self;
    /// Wraps a raw value.
    fn from_raw(raw: u32) -> Self;
    /// Raw value.
    fn raw(self) -> u32;
}

/// Common surface of the 64-bit document keys.
pub trait DocKey: Copy + Eq + core::hash::Hash + core::fmt::Debug {
    /// The zero key, never allocated.
    const NONE: Self;
    /// Wraps a raw value.
    fn from_raw(raw: u64) -> Self;
    /// Raw value.
    fn raw(self) -> u64;
}

/// Declares a typed `u32` render id with an all-ones `INVALID` sentinel.
#[macro_export]
macro_rules! render_id {
    ($(#[$meta:meta])* $name:ident) => {
        $(#[$meta])*
        #[repr(transparent)]
        #[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
        pub struct $name(pub u32);

        impl $name {
            /// The all-ones sentinel meaning no object.
            pub const INVALID: Self = Self(u32::MAX);

            /// Wraps a raw value.
            #[inline]
            pub const fn new(raw: u32) -> Self {
                Self(raw)
            }

            /// Id for an array index; `INVALID` when it does not fit below the sentinel.
            #[inline]
            pub fn from_index(i: usize) -> Self {
                if i < u32::MAX as usize { Self(i as u32) } else { Self::INVALID }
            }

            /// Raw value.
            #[inline]
            pub const fn raw(self) -> u32 {
                self.0
            }

            /// Raw value as an array index.
            #[inline]
            pub const fn index(self) -> usize {
                self.0 as usize
            }

            /// True unless this is the sentinel.
            #[inline]
            pub const fn is_valid(self) -> bool {
                self.0 != u32::MAX
            }
        }

        impl Default for $name {
            fn default() -> Self {
                Self::INVALID
            }
        }

        impl core::fmt::Display for $name {
            fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
                if self.is_valid() {
                    write!(f, "{}({})", stringify!($name), self.0)
                } else {
                    write!(f, "{}(invalid)", stringify!($name))
                }
            }
        }

        impl $crate::ids::RenderId for $name {
            const INVALID: Self = Self(u32::MAX);
            #[inline]
            fn from_raw(raw: u32) -> Self {
                Self(raw)
            }
            #[inline]
            fn raw(self) -> u32 {
                self.0
            }
        }
    };
}

/// Declares a 64-bit document key; zero is `NONE`, text form is the decimal value.
#[macro_export]
macro_rules! doc_key {
    ($(#[$meta:meta])* $name:ident) => {
        $(#[$meta])*
        #[repr(transparent)]
        #[derive(Clone, Copy, Debug, Default, PartialEq, Eq, Hash, PartialOrd, Ord)]
        pub struct $name(pub u64);

        impl $name {
            /// The zero key, never allocated.
            pub const NONE: Self = Self(0);

            /// Wraps a raw value.
            #[inline]
            pub const fn new(raw: u64) -> Self {
                Self(raw)
            }

            /// Raw value.
            #[inline]
            pub const fn raw(self) -> u64 {
                self.0
            }

            /// True unless this is `NONE`.
            #[inline]
            pub const fn is_some(self) -> bool {
                self.0 != 0
            }
        }

        impl From<u64> for $name {
            fn from(v: u64) -> Self {
                Self(v)
            }
        }

        impl From<$name> for u64 {
            fn from(k: $name) -> u64 {
                k.0
            }
        }

        impl core::fmt::Display for $name {
            fn fmt(&self, f: &mut core::fmt::Formatter<'_>) -> core::fmt::Result {
                write!(f, "{}", self.0)
            }
        }

        impl core::str::FromStr for $name {
            type Err = $crate::error::CoreError;
            fn from_str(s: &str) -> core::result::Result<Self, Self::Err> {
                s.trim().parse::<u64>().map(Self).map_err(|_| $crate::error::CoreError::ParseKey(s.to_string()))
            }
        }

        impl $crate::ids::DocKey for $name {
            const NONE: Self = Self(0);
            #[inline]
            fn from_raw(raw: u64) -> Self {
                Self(raw)
            }
            #[inline]
            fn raw(self) -> u64 {
                self.0
            }
        }
    };
}

render_id!(
    /// Index of an instance in a render snapshot.
    InstanceId
);
render_id!(
    /// Index of a mesh in a render snapshot.
    MeshId
);
render_id!(
    /// Index of a material in a render snapshot.
    MaterialId
);
render_id!(
    /// Index of a light in a render snapshot.
    LightId
);
render_id!(
    /// Index of a texture in a render snapshot.
    TextureId
);

doc_key!(
    /// Stable id of a document node.
    NodeId
);
doc_key!(
    /// Stable key of a shared mesh in the document.
    MeshKey
);
doc_key!(
    /// Stable key of a material in the document.
    MaterialKey
);
doc_key!(
    /// Stable key of a texture in the document.
    TextureKey
);

/// Monotonic allocator shared by every document key type; starts at 1.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct KeyGen {
    next: u64,
}

impl Default for KeyGen {
    fn default() -> Self {
        Self::new()
    }
}

impl KeyGen {
    /// Allocator whose first key is 1.
    pub const fn new() -> Self {
        Self { next: 1 }
    }

    /// Allocator resuming at `next` (values below 1 become 1).
    pub const fn starting_at(next: u64) -> Self {
        Self { next: if next == 0 { 1 } else { next } }
    }

    /// Next raw value, advancing; saturates at `u64::MAX`.
    pub fn next_raw(&mut self) -> u64 {
        let v = self.next;
        self.next = self.next.saturating_add(1);
        v
    }

    /// Next key of any document key type.
    pub fn next_key<K: DocKey>(&mut self) -> K {
        K::from_raw(self.next_raw())
    }

    /// Ensures future keys are above `raw` (call for every key loaded from a file).
    pub fn observe(&mut self, raw: u64) {
        if raw >= self.next {
            self.next = raw.saturating_add(1);
        }
    }

    /// The value the next allocation will return.
    pub const fn peek(&self) -> u64 {
        self.next
    }
}
