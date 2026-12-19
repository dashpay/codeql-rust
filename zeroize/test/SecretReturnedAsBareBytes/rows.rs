use zeroize::Zeroizing;

// Derives a key, secret by a `secretValues` row.
fn derive(seed: u8) -> [u8; 32] {
    [seed; 32]
}

// Returns a derived key as bare bytes.
pub fn derived(seed: u8) -> [u8; 32] {
    derive(seed) // $ Alert
}

// Returns a derived key in `Zeroizing`.
pub fn derived_wrapped(seed: u8) -> Zeroizing<[u8; 32]> {
    Zeroizing::new(derive(seed))
}
