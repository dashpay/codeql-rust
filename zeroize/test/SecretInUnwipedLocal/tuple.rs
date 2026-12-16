use super::escape::Key;
use zeroize::Zeroizing;

// Holds a copy in a tuple.
pub fn pair(key: &Key) -> u8 {
    let held = (key.0, 1u8); // $ Alert
    held.1
}

// Holds a copy whose type inference leaves open.
pub fn open(key: &Key) -> u8 {
    let held = (key.0.to_vec(), 1u8); // $ Alert
    held.1
}

// Holds a copy beside one that erases itself.
pub fn beside(key: &Key) -> u8 {
    let held = (key.0, [Zeroizing::new(key.0)]); // $ Alert
    held.0[0]
}

// Holds a copy in a `Result` in a tuple.
pub fn fallible(key: &Key) -> u8 {
    let held = (Ok::<[u8; 32], ()>(key.0), 1u8); // $ Alert
    held.1
}

// Holds a copy in `Zeroizing`, and a borrow, which owns nothing.
pub fn wrapped(key: &Key) -> u8 {
    let held = (Zeroizing::new(key.0), &key.0, 1u8);
    held.2
}
