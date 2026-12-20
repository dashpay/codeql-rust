use super::escape::Key;
use zeroize::{Zeroize, Zeroizing};

// Holds a copy in an `Option`, which erases nothing.
pub fn array(key: &Key) -> bool {
    let held: Option<[u8; 32]> = Some(key.0); // $ Alert
    held.is_some()
}

// Copies the payload out, and leaves the `Option` as it was.
pub fn copied(key: &Key) -> Zeroizing<[u8; 32]> {
    let held = Some(key.0); // $ Alert
    Zeroizing::new(held.unwrap())
}

// Moves the payload out, as a `Vec` is no copy.
pub fn moved(key: &Key) -> Zeroizing<Vec<u8>> {
    let held: Option<Vec<u8>> = Some(key.0.to_vec());
    Zeroizing::new(held.unwrap())
}

// Hands the payload to what a pattern binds, which answers for it.
pub fn matched(key: &Key) -> usize {
    let held: Option<Vec<u8>> = Some(key.0.to_vec());
    if let Some(bytes) = held { // $ Alert
        bytes.len()
    } else {
        0
    }
}

// Erases the payload in place.
pub fn erased(key: &Key) -> bool {
    let mut held = Some(key.0);
    if let Some(bytes) = held.as_mut() {
        bytes.zeroize();
    }
    held.is_some()
}

// Holds a copy in `Zeroizing`.
pub fn wrapped(key: &Key) -> bool {
    let held = Some(Zeroizing::new(key.0));
    held.is_some()
}

// Holds a borrow, which owns nothing.
pub fn borrowed(key: &Key) -> bool {
    let view: Option<&[u8; 32]> = Some(&key.0);
    view.is_some()
}

// Holds a scalar and a `()`, which have nothing to erase.
pub fn scalar(key: &Key) -> bool {
    let first: Option<u8> = key.0.first().copied();
    let found: Option<()> = first.map(|_| ());
    found.is_some()
}

// Holds an iterator that borrows, whose type inference leaves open.
pub fn iterated(key: &Key) -> bool {
    let items = Some(key.0.iter()); // $ SPURIOUS: Alert
    items.is_some()
}

// Copies a tag out and borrows the rest, which the `Option` still owns.
pub fn tagged(key: &Key) -> usize {
    let held: Option<(u8, Vec<u8>)> = Some((1, key.0.to_vec())); // $ Alert
    if let Some((tag, ref bytes)) = held {
        return bytes.len() + usize::from(tag);
    }
    0
}

// Moves the bytes out along with the tag.
pub fn untagged(key: &Key) -> usize {
    let held: Option<(u8, Zeroizing<Vec<u8>>, Vec<u8>)> =
        Some((1, Zeroizing::new(Vec::new()), key.0.to_vec()));
    if let Some((_, _, mut bytes)) = held {
        bytes.zeroize();
        return bytes.len();
    }
    0
}

// Erases one of the two copies it holds.
pub fn half_erased(key: &Key) -> bool {
    let mut held = Some((key.0, key.0)); // $ Alert
    if let Some((first, _)) = held.as_mut() {
        first.zeroize();
    }
    held.is_some()
}

// Holds an array of `Vec`s, which moves and is erased where it lands.
pub fn unwrapped(key: &Key) -> usize {
    let held: Option<[Vec<u8>; 1]> = Some([key.0.to_vec()]);
    let [mut bytes] = held.unwrap();
    bytes.zeroize();
    bytes.len()
}

// Holds arrays of what moves, so nothing stays in the `Option`.
pub fn rows(key: &Key) -> usize {
    let held: Option<[[Vec<u8>; 1]; 1]> = Some([[key.0.to_vec()]]);
    let [[mut bytes]] = held.unwrap();
    bytes.zeroize();
    bytes.len()
}

// Erases all that it holds but a scalar.
pub fn tag_kept(key: &Key) -> bool {
    let mut held = Some((1u8, key.0));
    if let Some((_, bytes)) = held.as_mut() {
        bytes.zeroize();
    }
    held.is_some()
}

// Skips over what it does not erase.
pub fn rest_kept(key: &Key) -> bool {
    let mut held = Some((key.0, 1u8, key.0)); // $ Alert
    if let Some((bytes, ..)) = held.as_mut() {
        bytes.zeroize();
    }
    held.is_some()
}

// Holds an array that moves out, whose items inference leaves open.
pub fn unwrapped_untyped(key: &Key) -> usize {
    let held = Some([key.0.to_vec()]); // $ SPURIOUS: Alert
    let [mut bytes] = held.unwrap();
    bytes.zeroize();
    bytes.len()
}

// Erases each of the two copies it holds.
pub fn both_erased(key: &Key) -> bool {
    let mut held = Some((key.0, key.0));
    if let Some((first, second)) = held.as_mut() {
        first.zeroize();
        second.zeroize();
    }
    held.is_some()
}

// Erases one byte of what the `Option` holds.
pub fn byte_erased(key: &Key) -> bool {
    let mut held = Some(key.0); // $ Alert
    if let Some(bytes) = held.as_mut() {
        bytes[0].zeroize();
    }
    held.is_some()
}

// Erases one copy on each branch, which leaves the other behind.
pub fn split_erased(key: &Key, first_only: bool) -> bool {
    let mut held = Some((key.0, key.0)); // $ Alert
    if let Some((first, second)) = held.as_mut() {
        if first_only {
            first.zeroize();
        } else {
            second.zeroize();
        }
    }
    held.is_some()
}

// Erases both copies on each branch.
pub fn split_both(key: &Key, first_last: bool) -> bool {
    let mut held = Some((key.0, key.0));
    if let Some((first, second)) = held.as_mut() {
        if first_last {
            second.zeroize();
            first.zeroize();
        } else {
            first.zeroize();
            second.zeroize();
        }
    }
    held.is_some()
}
