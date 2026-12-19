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
}

// A module beside it is not.
pub mod unsealed {
    pub fn open(sk: &[u8]) -> u8 {
        if sk[0] & 1 == 1 { 1 } else { 0 }
    }
}
