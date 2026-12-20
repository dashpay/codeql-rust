use super::escape::Key;
use zeroize::{Zeroize, ZeroizeOnDrop};

// Each type erases what it holds when dropped.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Sealed(pub [u8; 32]);

#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Boxed {
    pub bytes: [u8; 32],
}

// A function named like the type above, which keeps nothing it is given.
#[allow(non_snake_case)]
pub fn Boxed(_bytes: [u8; 32]) -> Boxed {
    Boxed { bytes: [0u8; 32] }
}

// Hands the local back in a type that erases it.
pub fn sealed(key: &Key) -> Sealed {
    let copy = key.0;
    Sealed(copy)
}

impl Sealed {
    // The same, through `Self`.
    pub fn from_key(key: &Key) -> Self {
        let copy = key.0;
        Self(copy)
    }
}

// Hands the local to a function named like the type, which drops it.
pub fn boxed(key: &Key) -> Boxed {
    let copy = key.0; // $ Alert
    Boxed(copy)
}
