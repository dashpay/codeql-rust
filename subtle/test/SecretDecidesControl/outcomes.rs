use super::scalar::{Limbs, Scalar};

impl Scalar {
    // Asks whether a limb is past a bound, which tells part of the secret.
    pub fn exceeds(&self, m: u64) -> u64 {
        if self.0[0].checked_sub(m).is_some() { 1 } else { 0 } // $ Alert
    }

    // Asks whether a limb fits a byte, which tells part of the secret.
    pub fn fits(&self) -> u64 {
        if u8::try_from(self.0[0]).is_ok() { 1 } else { 0 } // $ Alert
    }

    // Asks a length, which is public.
    pub fn measures(&self) -> u64 {
        let limbs: &[u64] = &self.0;
        if limbs.len() > 2 { 1 } else { 0 }
    }

    // Asks a method of its own that is named like a length but returns a limb.
    pub fn sized(&self) -> u64 {
        if Limbs([self.0[0], self.0[1]]).capacity() > 2 { 1 } else { 0 } // $ Alert
    }

    // Asks whether an inverse exists, which a caller learns anyway.
    pub fn invertible(&self) -> u64 {
        if self.inverse().is_some() { 1 } else { 0 }
    }

    // Matches on an option that holds a limb.
    pub fn wraps(&self) -> u64 {
        match Some(self.0[0]) { // $ Alert
            Some(0) => 1,
            _ => 0,
        }
    }

    fn inverse(&self) -> Option<Scalar> {
        Some(Scalar([self.0[0] ^ 1, self.0[1], self.0[2], self.0[3]]))
    }
}

impl Limbs {
    // Returns the first limb.
    fn capacity(&self) -> u64 {
        self.0[0]
    }
}
