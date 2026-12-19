use super::scalar::Scalar;
use core::cmp::Reverse;
use core::num::Wrapping;

// Wraps a limb in an option, keeping it whole.
fn lookup(k: u64) -> Option<u64> {
    Some(k ^ 1)
}

// Wraps a limb in a result, keeping it whole.
fn lookup_ok(k: u64) -> Result<u64, ()> {
    Ok(k ^ 1)
}

// Pairs a limb with another.
fn pair(k: u64) -> (u64, u64) {
    (k, k ^ 1)
}

impl Scalar {
    // Compares an option that holds a limb.
    pub fn equals_some(&self, o: Option<u64>) -> u64 {
        if Some(self.0[0]) == o { 1 } else { 0 } // $ Alert
    }

    // Orders an option that holds a limb.
    pub fn orders_some(&self, o: Option<u64>) -> u64 {
        if Some(self.0[0]) < o { 1 } else { 0 } // $ Alert
    }

    // Compares a result that holds a limb.
    pub fn equals_ok(&self, o: Result<u64, ()>) -> u64 {
        if Ok(self.0[0]) == o { 1 } else { 0 } // $ Alert
    }

    // Compares a sum taken in a wrapper.
    pub fn wraps_sum(&self) -> u64 {
        if (Wrapping(self.0[0]) + Wrapping(1)).0 > 3 { 1 } else { 0 } // $ Alert
    }

    // Orders limbs through a wrapper.
    pub fn reverses(&self, o: u64) -> u64 {
        if Reverse(self.0[0]) < Reverse(o) { 1 } else { 0 } // $ Alert
    }

    // Compares what a dependency maps out of an option of a limb.
    pub fn maps_some(&self) -> u64 {
        if Some(self.0[0]).map(|x| x & 1) == Some(1) { 1 } else { 0 } // $ Alert
    }

    // Compares what a dependency picks from options of a limb.
    pub fn picks_some(&self) -> u64 {
        if core::cmp::max(Some(self.0[0]), None) == Some(1) { 1 } else { 0 } // $ Alert
    }

    // Compares an option a helper builds from a limb.
    pub fn looks_up_some(&self) -> u64 {
        if lookup(self.0[0]) == Some(3) { 1 } else { 0 } // $ Alert
    }

    // Compares a result a helper builds from a limb.
    pub fn looks_up_ok(&self) -> u64 {
        if lookup_ok(self.0[0]) == Ok(3) { 1 } else { 0 } // $ Alert
    }

    // Compares a pair a helper builds from a limb.
    pub fn pairs(&self) -> u64 {
        if pair(self.0[0]) == (1, 2) { 1 } else { 0 } // $ Alert
    }

    // Asks whether an option of a limb holds one, which it always does.
    pub fn holds_some(&self) -> u64 {
        if Some(self.0[0]).is_some() { 1 } else { 0 }
    }

    // Asks whether a result of a limb succeeded, which it always does.
    pub fn holds_ok(&self) -> u64 {
        if Ok::<u64, ()>(self.0[0]).is_ok() { 1 } else { 0 }
    }
}
