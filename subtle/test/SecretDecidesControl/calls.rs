use super::scalar::{Limbs, Scalar};

impl Scalar {
    // Compares a count its helper fixes, whatever the limbs.
    pub fn counts_limbs(&self) -> u64 {
        if limb_count(&self.0) > 2 { 1 } else { 0 }
    }

    // Compares the limb its helper picks out.
    pub fn picks(&self) -> u64 {
        if first(&self.0) > 2 { 1 } else { 0 } // $ Alert
    }

    // Compares what a dependency computes from a limb.
    pub fn bounds(&self) -> u64 {
        if u64::max(self.0[0], 1) > 2 { 1 } else { 0 } // $ Alert
    }

    // Compares a width its method fixes, whatever the limbs.
    pub fn wide(&self) -> u64 {
        if Limbs([self.0[0], self.0[1]]).width() > 2 { 1 } else { 0 }
    }

    // Compares the limb its method picks out.
    pub fn low(&self) -> u64 {
        if Limbs([self.0[0], self.0[1]]).low() > 2 { 1 } else { 0 } // $ Alert
    }

    // Compares what an operator of its own fixes, whatever the limb.
    pub fn differs(&self) -> u64 {
        if self.0[0] - Limbs([0, 0]) > 1 { 1 } else { 0 }
    }

    // Compares the sum an operator of its own takes of a limb.
    pub fn sums(&self) -> u64 {
        if self.0[0] + Limbs([0, 0]) > 1 { 1 } else { 0 } // $ Alert
    }

    // Compares what a dependency's method computes from a limb.
    pub fn rotates(&self) -> u64 {
        if self.0[0].rotate_left(3) > 2 { 1 } else { 0 } // $ Alert
    }
}

// Ignores the limbs, so returns nothing of them.
fn limb_count(_: &[u64; 4]) -> usize {
    4
}

// Returns the first limb.
fn first(l: &[u64; 4]) -> u64 {
    l[0]
}

impl Limbs {
    // Ignores the limbs, so returns nothing of them.
    fn width(&self) -> u64 {
        2
    }

    // Returns the first limb.
    fn low(&self) -> u64 {
        self.0[0]
    }
}

impl core::ops::Sub<Limbs> for u64 {
    type Output = u64;

    // Ignores both sides, so returns nothing of them.
    fn sub(self, _: Limbs) -> u64 {
        2
    }
}

impl core::ops::Add<Limbs> for u64 {
    type Output = u64;

    // Adds the first limb.
    fn add(self, rhs: Limbs) -> u64 {
        self.wrapping_add(rhs.0[0])
    }
}
