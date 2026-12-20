use super::escape::Key;
use std::borrow::Cow;

// A dependency's variant holds a copy of the key.
pub fn cow(key: &Key) -> usize {
    let held: Cow<[u8]> = Cow::Owned(key.0.to_vec()); // $ Alert
    core::mem::size_of_val(&held)
}

// A dependency's tuple struct holds it.
pub fn reversed(key: &Key) -> usize {
    let held = core::cmp::Reverse(key.0); // $ Alert
    core::mem::size_of_val(&held)
}

// A dependency's struct holds it in a named field.
pub fn ranged(key: &Key) -> usize {
    let held = core::ops::Range { start: key.0, end: [0u8; 32] }; // $ Alert
    core::mem::size_of_val(&held)
}

// The struct holds public bytes.
pub fn ranged_public(seed: &[u8; 32]) -> usize {
    let held = core::ops::Range { start: *seed, end: [0u8; 32] };
    core::mem::size_of_val(&held)
}
