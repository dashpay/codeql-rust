use super::escape::Key;

// Secret by model rows. A pattern takes their fields apart.
#[derive(Clone, Copy)]
pub struct Owned(pub [u8; 32]);

#[derive(Clone, Copy)]
pub struct Named {
    pub bytes: [u8; 32],
    pub tag: u8,
}

#[derive(Clone, Copy)]
pub struct Pair(pub ([u8; 32], u8));

// Takes a copy of the key out by value.
pub fn owned(input: Owned) -> u8 {
    let Owned(bytes) = input; // $ Alert
    bytes[0]
}

// Takes the key out by name, beside a tag.
pub fn named(input: Named) -> u8 {
    let Named { bytes, tag } = input; // $ Alert
    bytes[0] ^ tag
}

// Takes the key out of a tuple field.
pub fn paired(input: Pair) -> u8 {
    let Pair((bytes, tag)) = input; // $ Alert
    bytes[0] ^ tag
}

// Borrows the key through a reference, which copies nothing.
pub fn borrowed(input: &Key) -> u8 {
    let Key(bytes) = input;
    bytes[0]
}

// Copies the key out of what a pattern borrows.
pub fn copied(input: &Key) -> u8 {
    let Key(bytes) = input;
    let copy: [u8; 32] = *bytes; // $ Alert
    copy[0]
}

// The same, with no type written. Inference gives the borrow the type of the
// field, so the copy has none.
pub fn copied_untyped(input: &Key) -> u8 {
    let Key(bytes) = input;
    let copy = *bytes; // $ MISSING: Alert
    copy[0]
}

// Takes the key itself through the reference.
pub fn dereferenced(input: &Key) -> u8 {
    let &Key(bytes) = input; // $ Alert
    bytes[0]
}

// A `secretParameters` row names the binding. A receiver yields it owned.
pub fn received(rx: &std::sync::mpsc::Receiver<[u8; 32]>) -> usize {
    let mut n = 0;
    for key in rx { // $ Alert
        n += key.len();
    }
    n
}

// The same, borrowed from a slice.
pub fn listed(keys: &[[u8; 32]]) -> usize {
    let mut n = 0;
    for key in keys {
        n += key.len();
    }
    n
}
