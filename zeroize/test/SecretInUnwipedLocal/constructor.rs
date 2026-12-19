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

// Hands the local back in a type that erases it, inside an `Option`.
pub fn maybe_sealed(key: &Key) -> Option<Sealed> {
    let copy = key.0;
    Some(Sealed(copy))
}

pub enum Raw {
    Bytes([u8; 32]),
}

// Hands the local back in a variant that does not erase it.
pub fn raw(key: &Key) -> Raw {
    let copy = key.0; // $ Alert
    Raw::Bytes(copy)
}

// Builds a variant of the local and keeps it here.
pub fn raw_kept(key: &Key) -> usize {
    let copy = key.0; // $ Alert
    let held = Raw::Bytes(copy);
    core::mem::size_of_val(&held)
}

// Hands the local back in an array.
pub fn halves(key: &Key) -> [[u8; 32]; 2] {
    let copy = key.0;
    [copy, copy]
}

// Hands the local back in an array of copies.
pub fn repeated(key: &Key) -> [[u8; 32]; 2] {
    let copy = key.0;
    [copy; 2]
}

// Hands the local back in an `Err`, which no rule reports.
pub fn failed(key: &Key) -> Result<(), [u8; 32]> {
    let copy = key.0; // $ Alert
    Err(copy)
}

// Hands the local back in a dependency's wrapper that does not erase it.
pub fn reversed(key: &Key) -> core::cmp::Reverse<[u8; 32]> {
    let copy = key.0; // $ Alert
    core::cmp::Reverse(copy)
}

// Hands the local back in a variant inside a tuple.
pub fn raw_paired(key: &Key) -> (Raw, u8) {
    let copy = key.0; // $ Alert
    (Raw::Bytes(copy), 1)
}

// Hands the local back in a variant inside an `Option`.
pub fn maybe_raw(key: &Key) -> Option<Raw> {
    let copy = key.0; // $ Alert
    Some(Raw::Bytes(copy))
}

pub struct Holder {
    pub bytes: [u8; 32],
}

// Hands the local back in a struct inside an array.
pub fn holders(key: &Key) -> [Holder; 1] {
    let copy = key.0; // $ Alert
    [Holder { bytes: copy }]
}

// Hands the local back in a struct that does not erase it.
pub fn holder(key: &Key) -> Holder {
    let copy = key.0; // $ Alert
    Holder { bytes: copy }
}

// Hands the local back in a struct that erases it.
pub fn boxed_fields(key: &Key) -> Boxed {
    let copy = key.0;
    Boxed { bytes: copy }
}
