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
}

// Every function of a named module is under the rule.
pub mod sealed {
    pub fn open(sk: &[u8]) -> u8 {
        if sk[0] & 1 == 1 { 1 } else { 0 } // $ Alert
    }
}

// A module beside it is not.
pub mod unsealed {
    pub fn open(sk: &[u8]) -> u8 {
        if sk[0] & 1 == 1 { 1 } else { 0 }
    }
}
