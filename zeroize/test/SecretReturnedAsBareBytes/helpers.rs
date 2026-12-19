use zeroize::Zeroizing;

// Helpers in a directory of their own.
pub mod open;

// Hands a seed it declares secret to a helper in another directory.
pub fn exported(seed: &[u8; 32]) -> [u8; 32] {
    let held = Zeroizing::new(*seed);
    open::bare(&held) // $ Alert
}

// The same, to a helper that keeps it wrapped.
pub fn kept(seed: &[u8; 32]) -> Zeroizing<[u8; 32]> {
    let held = Zeroizing::new(*seed);
    open::wrapped(&held)
}
