// A crate that declares no secret type and names its secrets by variable.
pub fn tweaked(tweak: [u8; 32]) -> [u8; 32] {
    tweak // $ Alert
}

// The same over a variable no row names.
pub fn echoed(nonce: [u8; 32]) -> [u8; 32] {
    nonce
}
