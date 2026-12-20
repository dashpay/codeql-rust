// A crate that keeps its secrets in plain arrays and declares no secret type.
// Rows name its secrets instead.
use zeroize::Zeroizing;

// Derives a key, secret by a `secretValues` row.
pub fn derive(seed: u8) -> [u8; 32] {
    [seed; 32]
}

// Keeps a derived key in a local that never wipes.
pub fn derived(seed: u8) -> u8 {
    let held = derive(seed); // $ Alert
    held[0]
}

// Keeps a derived key in `Zeroizing`.
pub fn derived_wrapped(seed: u8) -> u8 {
    let held = Zeroizing::new(derive(seed));
    held[0]
}

// Keeps a copy of a parameter that a `secretParameters` row names.
pub fn expand(prk: &[u8; 32]) -> u8 {
    let held = *prk; // $ Alert
    held[0]
}

// Keeps a copy of a parameter that no row names.
pub fn extract(salt: &[u8; 32]) -> u8 {
    let held = *salt;
    held[0]
}

// Keeps the bytes of a dependency key, secret by a `secretTypes` row.
pub fn exported(sk: &blst::min_pk::SecretKey) -> u8 {
    let held = sk.to_bytes(); // $ Alert
    held[0]
}
