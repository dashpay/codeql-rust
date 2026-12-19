// A crate that keeps its secrets in plain arrays and declares no secret type.
// Rows name its secrets instead.
use zeroize::Zeroizing;

// Derives a key, secret by a `secretValues` row.
pub fn derive(seed: u8) -> [u8; 32] {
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

// Returns a copy of a parameter that a `secretParameters` row names.
pub fn expand(prk: &[u8; 32]) -> [u8; 32] {
    *prk // $ Alert
}

// Returns a copy of a parameter that no row names.
pub fn extract(salt: &[u8; 32]) -> [u8; 32] {
    *salt
}

// Returns the bytes of a dependency key, secret by a `secretTypes` row.
pub fn exported(sk: &blst::min_pk::SecretKey) -> [u8; 32] {
    sk.to_bytes() // $ Alert
}
