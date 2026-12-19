// A type both rows take.
pub struct Kept;

// A module where an item belongs, which a scope row of the same path must not
// hide.
pub mod inner {
    pub fn run() {}
}

// The same, for a waiver.
pub mod other {
    pub fn run() {}
} // $ Alert
