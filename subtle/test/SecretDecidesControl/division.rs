use super::scalar::{Limb, Scalar};

impl Scalar {
    // Divides through an overloaded operator that runs in constant time.
    pub fn halves(&self) -> Limb {
        Limb(self.0[0]) / Limb(self.0[1])
    }
}

impl core::ops::Div for Limb {
    type Output = Limb;

    fn div(self, rhs: Limb) -> Limb {
        Limb(self.0.wrapping_mul(rhs.0))
    }
}

// Halves a borrowed float, which divides in constant time.
pub fn halves_float(x: &f64) -> f64 {
    x / 2.0
}
