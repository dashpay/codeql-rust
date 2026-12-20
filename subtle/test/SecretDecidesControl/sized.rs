use super::scalar::Scalar;
use arrayvec::{ArrayString, ArrayVec};

impl Scalar {
    // Asks the length of a fixed-capacity vector of limbs, which is public.
    pub fn counts_held(&self) -> u64 {
        let v: ArrayVec<u64, 4> = self.0.iter().copied().collect();
        if v.len() > 2 { 1 } else { 0 }
    }

    // Asks whether that vector is empty, which is public.
    pub fn holds_none(&self) -> u64 {
        let v: ArrayVec<u64, 4> = self.0.iter().copied().collect();
        if v.is_empty() { 1 } else { 0 }
    }

    // Asks its capacity, which is public.
    pub fn holds_up_to(&self) -> u64 {
        let v: ArrayVec<u64, 4> = self.0.iter().copied().collect();
        if v.capacity() > 2 { 1 } else { 0 }
    }

    // Asks the length of text made from a limb, which is public.
    pub fn spells(&self) -> u64 {
        let mut s = ArrayString::<32>::new();
        s.push(char::from(self.0[0] as u8));
        if s.len() > 3 { 1 } else { 0 }
    }

    // Compares the first limb held in that vector.
    pub fn holds_first(&self) -> u64 {
        let v: ArrayVec<u64, 4> = self.0.iter().copied().collect();
        if v[0] > 2 { 1 } else { 0 } // $ Alert
    }
}
