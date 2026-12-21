// A crate where only some functions must run in constant time.

// Not named, but called from a named function, so under the same rule.
fn select(bit: u8, a: u64, b: u64) -> u64 {
    if bit == 1 { a } else { b } // $ Alert
}

// Named by a `constantTimeTargets` row.
pub fn ladder(sk: &[u8], a: u64, b: u64) -> u64 {
    if sk[0] & 1 == 1 { // $ Alert
        return a;
    }
    select(sk[1] & 1, a, b)
}

// Neither named nor called from a named function.
pub fn verify(sk: &[u8]) -> bool {
    if sk[0] & 1 == 1 { true } else { false }
}

// Every method of a named type is under the rule.
pub struct Key;

impl Key {
    pub fn bit(&self, sk: &[u8]) -> u8 {
        if sk[0] & 1 == 1 { 1 } else { 0 } // $ Alert
    }

    // An opaque adapter runs a closure that captures a secret bit.
    pub fn captured(&self, sk: &[u8], table: &[u8; 16]) -> u8 {
        let bit = sk[0] & 1;
        if table.iter().any(|t| *t == bit) { 1 } else { 0 } // $ Alert
    }

    // The same, counted before the branch.
    pub fn counted(&self, sk: &[u8], table: &[u8; 16]) -> u8 {
        let byte = sk[0];
        let hits = table.iter().filter(|t| byte == **t).count();
        if hits > 0 { 1 } else { 0 } // $ Alert
    }

    // The closure captures a public bit.
    pub fn captured_public(&self, table: &[u8; 16]) -> u8 {
        let bit = table[0] & 1;
        if table.iter().any(|t| *t == bit) { 1 } else { 0 }
    }
}

// Every function of a named module is under the rule.
pub mod sealed {
    pub fn open(sk: &[u8]) -> u8 {
        if sk[0] & 1 == 1 { 1 } else { 0 } // $ Alert
    }

    // Branches on a scratch buffer it erases by hand, which marks it secret.
    pub fn erased(seed: &[u8; 32]) -> u8 {
        let mut scratch = *seed;
        let bit = scratch[0] & 1;
        unsafe { core::ptr::write_volatile(&mut scratch, [0u8; 32]) };
        if bit == 1 { 1 } else { 0 } // $ Alert
    }

    // Branches on a copy it does not erase, which nothing marks secret.
    pub fn copied(seed: &[u8; 32]) -> u8 {
        let copy = *seed;
        if copy[0] & 1 == 1 { 1 } else { 0 }
    }

    // Indexes by the payload of an `Option` it erases in place.
    pub fn erased_payload(seed: &[u8; 32], table: &[u8; 32]) -> u8 {
        let mut held = Some(*seed);
        let first = held.unwrap()[0];
        if let Some(bytes) = held.as_mut() {
            unsafe { core::ptr::write_volatile(&mut *bytes, [0u8; 32]) };
        }
        table[first as usize & 31] // $ Alert
    }

    // Indexes by the payload of an `Option` it does not erase.
    pub fn kept_payload(seed: &[u8; 32], table: &[u8; 32]) -> u8 {
        let held = Some(*seed);
        let first = held.unwrap()[0];
        table[first as usize & 31]
    }

    pub struct Pad {
        state: [u8; 32],
        held: Option<[u8; 32]>,
    }

    impl Pad {
        // Branches on a field of `self` it erases by hand.
        pub fn erased_field(&mut self) -> u8 {
            let bit = self.state[0] & 1;
            unsafe { core::ptr::write_volatile(&mut self.state, [0u8; 32]) };
            if bit == 1 { 1 } else { 0 } // $ Alert
        }

        // Branches on a field of `self` it does not erase.
        pub fn kept_field(&mut self) -> u8 {
            let bit = self.state[0] & 1;
            if bit == 1 { 1 } else { 0 }
        }

        // Branches on a field of `self` it erases through a borrow of it.
        pub fn erased_alias(&mut self) -> u8 {
            let bit = self.state[0] & 1;
            let b = &mut self.state;
            unsafe { core::ptr::write_volatile(&mut *b, [0u8; 32]) };
            if bit == 1 { 1 } else { 0 } // $ Alert
        }

        // Branches on a payload it erases through a local holding its loan.
        pub fn erased_lent(&mut self) -> u8 {
            let bit = self.held.unwrap()[0] & 1;
            let b = self.held.as_mut().unwrap();
            unsafe { core::ptr::write_volatile(&mut *b, [0u8; 32]) };
            if bit == 1 { 1 } else { 0 } // $ Alert
        }
    }
}

// A module beside it is not.
pub mod unsealed {
    pub fn open(sk: &[u8]) -> u8 {
        if sk[0] & 1 == 1 { 1 } else { 0 }
    }
}
