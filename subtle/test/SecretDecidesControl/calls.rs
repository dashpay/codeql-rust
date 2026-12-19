use super::scalar::Scalar;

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
}

// Ignores the limbs, so returns nothing of them.
fn limb_count(_: &[u64; 4]) -> usize {
    4
}

// Returns the first limb.
fn first(l: &[u64; 4]) -> u64 {
    l[0]
}
