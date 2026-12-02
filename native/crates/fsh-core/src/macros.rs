macro_rules! componentwise {
    ($t:ident { $($f:ident),+ }) => {
        impl $t {
            /// Builds a value with every component set to `v`.
            #[inline]
            pub const fn splat(v: f32) -> Self {
                Self { $($f: v),+ }
            }

            /// Applies `op` to every component.
            #[inline]
            pub fn map(self, op: impl Fn(f32) -> f32) -> Self {
                Self { $($f: op(self.$f)),+ }
            }

            /// Componentwise minimum.
            #[inline]
            pub fn min(self, o: Self) -> Self {
                Self { $($f: self.$f.min(o.$f)),+ }
            }

            /// Componentwise maximum.
            #[inline]
            pub fn max(self, o: Self) -> Self {
                Self { $($f: self.$f.max(o.$f)),+ }
            }

            /// Componentwise absolute value.
            #[inline]
            pub fn abs(self) -> Self {
                Self { $($f: self.$f.abs()),+ }
            }

            /// Componentwise clamp to `[lo, hi]`.
            #[inline]
            pub fn clamp(self, lo: f32, hi: f32) -> Self {
                Self { $($f: crate::math::clamp(self.$f, lo, hi)),+ }
            }

            /// Smallest component.
            #[inline]
            pub fn min_element(self) -> f32 {
                let mut m = f32::INFINITY;
                $(m = m.min(self.$f);)+
                m
            }

            /// Largest component.
            #[inline]
            pub fn max_element(self) -> f32 {
                let mut m = f32::NEG_INFINITY;
                $(m = m.max(self.$f);)+
                m
            }

            /// Sum of the components.
            #[inline]
            pub fn sum(self) -> f32 {
                0.0 $(+ self.$f)+
            }

            /// True when every component is finite.
            #[inline]
            pub fn is_finite(self) -> bool {
                true $(&& self.$f.is_finite())+
            }

            /// True when any component is NaN.
            #[inline]
            pub fn has_nan(self) -> bool {
                false $(|| self.$f.is_nan())+
            }

            /// Linear interpolation between `self` and `o`.
            #[inline]
            pub fn lerp(self, o: Self, t: f32) -> Self {
                Self { $($f: self.$f + (o.$f - self.$f) * t),+ }
            }
        }

        impl core::ops::Add for $t {
            type Output = Self;
            #[inline]
            fn add(self, o: Self) -> Self { Self { $($f: self.$f + o.$f),+ } }
        }
        impl core::ops::Sub for $t {
            type Output = Self;
            #[inline]
            fn sub(self, o: Self) -> Self { Self { $($f: self.$f - o.$f),+ } }
        }
        impl core::ops::Mul for $t {
            type Output = Self;
            #[inline]
            fn mul(self, o: Self) -> Self { Self { $($f: self.$f * o.$f),+ } }
        }
        impl core::ops::Div for $t {
            type Output = Self;
            #[inline]
            fn div(self, o: Self) -> Self { Self { $($f: self.$f / o.$f),+ } }
        }
        impl core::ops::Mul<f32> for $t {
            type Output = Self;
            #[inline]
            fn mul(self, s: f32) -> Self { Self { $($f: self.$f * s),+ } }
        }
        impl core::ops::Mul<$t> for f32 {
            type Output = $t;
            #[inline]
            fn mul(self, v: $t) -> $t { $t { $($f: self * v.$f),+ } }
        }
        impl core::ops::Div<f32> for $t {
            type Output = Self;
            #[inline]
            fn div(self, s: f32) -> Self {
                let r = 1.0 / s;
                Self { $($f: self.$f * r),+ }
            }
        }
        impl core::ops::Neg for $t {
            type Output = Self;
            #[inline]
            fn neg(self) -> Self { Self { $($f: -self.$f),+ } }
        }
        impl core::ops::AddAssign for $t {
            #[inline]
            fn add_assign(&mut self, o: Self) { $(self.$f += o.$f;)+ }
        }
        impl core::ops::SubAssign for $t {
            #[inline]
            fn sub_assign(&mut self, o: Self) { $(self.$f -= o.$f;)+ }
        }
        impl core::ops::MulAssign for $t {
            #[inline]
            fn mul_assign(&mut self, o: Self) { $(self.$f *= o.$f;)+ }
        }
        impl core::ops::DivAssign for $t {
            #[inline]
            fn div_assign(&mut self, o: Self) { $(self.$f /= o.$f;)+ }
        }
        impl core::ops::MulAssign<f32> for $t {
            #[inline]
            fn mul_assign(&mut self, s: f32) { $(self.$f *= s;)+ }
        }
        impl core::ops::DivAssign<f32> for $t {
            #[inline]
            fn div_assign(&mut self, s: f32) {
                let r = 1.0 / s;
                $(self.$f *= r;)+
            }
        }
    };
}

macro_rules! indexable {
    ($t:ident, $n:literal { $($i:literal => $f:ident),+ }) => {
        impl core::ops::Index<usize> for $t {
            type Output = f32;
            #[inline]
            fn index(&self, i: usize) -> &f32 {
                match i {
                    $($i => &self.$f,)+
                    _ => panic!(concat!(stringify!($t), " index out of range")),
                }
            }
        }
        impl core::ops::IndexMut<usize> for $t {
            #[inline]
            fn index_mut(&mut self, i: usize) -> &mut f32 {
                match i {
                    $($i => &mut self.$f,)+
                    _ => panic!(concat!(stringify!($t), " index out of range")),
                }
            }
        }
        impl From<[f32; $n]> for $t {
            #[inline]
            fn from(a: [f32; $n]) -> Self { Self { $($f: a[$i]),+ } }
        }
        impl From<$t> for [f32; $n] {
            #[inline]
            fn from(v: $t) -> Self { [$(v.$f),+] }
        }
        impl $t {
            /// Components as an array.
            #[inline]
            pub const fn to_array(self) -> [f32; $n] { [$(self.$f),+] }

            /// Builds a value from an array.
            #[inline]
            pub const fn from_array(a: [f32; $n]) -> Self { Self { $($f: a[$i]),+ } }
        }
    };
}

macro_rules! vector_ops {
    ($t:ident { $($f:ident),+ }) => {
        impl $t {
            /// Dot product.
            #[inline]
            pub fn dot(self, o: Self) -> f32 {
                0.0 $(+ self.$f * o.$f)+
            }

            /// Squared length.
            #[inline]
            pub fn length_squared(self) -> f32 {
                self.dot(self)
            }

            /// Euclidean length.
            #[inline]
            pub fn length(self) -> f32 {
                self.dot(self).sqrt()
            }

            /// Distance to `o`.
            #[inline]
            pub fn distance(self, o: Self) -> f32 {
                (self - o).length()
            }

            /// Unit vector, or `None` when the length is zero or not finite.
            #[inline]
            pub fn try_normalize(self) -> Option<Self> {
                let l = self.length();
                if l > 0.0 && l.is_finite() { Some(self / l) } else { None }
            }

            /// Unit vector, or zero when the length is zero or not finite.
            #[inline]
            pub fn normalize(self) -> Self {
                self.try_normalize().unwrap_or(Self::splat(0.0))
            }

            /// Unit vector, or `fallback` when the length is zero or not finite.
            #[inline]
            pub fn normalize_or(self, fallback: Self) -> Self {
                self.try_normalize().unwrap_or(fallback)
            }

            /// Componentwise reciprocal (zero gives infinity).
            #[inline]
            pub fn recip(self) -> Self {
                Self { $($f: 1.0 / self.$f),+ }
            }
        }
    };
}
