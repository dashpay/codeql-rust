use crate::compare::Key;
use zeroize::{Zeroize, ZeroizeOnDrop};

// Erases itself on drop, which says it is secret, though no row names it.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Seed([u8; 32]);

impl Seed {
    // Stops at the first non-zero byte.
    pub fn is_null(&self) -> bool {
        self.0.iter().all(|b| *b == 0) // $ Alert
    }

    // Compares bytes with `==`, which is `memcmp`.
    pub fn matches(&self, other: &[u8; 32]) -> bool {
        self.0 == *other // $ Alert
    }
}

// Holds a secret that a row names, beside bytes of its own.
pub struct Wallet {
    pub key: Key,
    pub seed: [u8; 64],
}

impl Wallet {
    // Stops at the first non-zero byte of its own.
    pub fn is_empty(&self) -> bool {
        self.seed.iter().all(|b| *b == 0) // $ Alert
    }
}

// Only offers to erase, as a container of public values does too.
#[derive(Zeroize)]
pub struct Buffer([u8; 32]);

impl Buffer {
    pub fn is_null(&self) -> bool {
        self.0.iter().all(|b| *b == 0) // $ MISSING: Alert
    }
}

// Neither erases nor holds a secret.
pub struct Header([u8; 4]);

impl Header {
    pub fn is_null(&self) -> bool {
        self.0.iter().all(|b| *b == 0)
    }
}
