use super::scalar::{Limbs, Scalar};

impl Scalar {
    // Asks a method of its own, which runs under the rule itself.
    pub fn holds(&self) -> bool {
        Limbs([self.0[0], self.0[1]]).contains(7)
    }

    // Searches the limbs as a slice, stopping at the first match.
    pub fn finds(&self) -> bool {
        let limbs: &[u64] = &self.0;
        limbs.contains(&7) // $ Alert
    }

    // Searches the limbs through an iterator, stopping at the first match.
    pub fn places(&self) -> bool {
        let limbs: &[u64] = &self.0;
        limbs.iter().position(|l| *l == 7) == Some(0) // $ Alert
    }
}

impl Limbs {
    // Compares both limbs with `x`, stopping at neither.
    fn contains(&self, x: u64) -> bool {
        ((self.0[0] ^ x) | (self.0[1] ^ x)) == 0
    }
}
