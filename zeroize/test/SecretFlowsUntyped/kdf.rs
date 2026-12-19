// A crate that keeps its secrets in plain arrays and declares no secret type.
// Rows name its secrets instead.
use zeroize::Zeroizing;

// Derives a key, secret by a `secretValues` row.
pub fn derive(seed: u8) -> [u8; 32] {
    [seed; 32]
}

// Keeps a derived key in a local that never wipes.
pub fn derived(seed: u8) -> u8 {
    let held = derive(seed); // $ Alert[rust/zeroize/secret-in-unwiped-local]
    held[0]
}

// Keeps a derived key in `Zeroizing`.
pub fn derived_wrapped(seed: u8) -> u8 {
    let held = Zeroizing::new(derive(seed));
    held[0]
}

// Returns a derived key as bare bytes.
pub fn derived_bare(seed: u8) -> [u8; 32] {
    derive(seed) // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
}

// Returns a derived key in `Zeroizing`.
pub fn derived_zeroizing(seed: u8) -> Zeroizing<[u8; 32]> {
    Zeroizing::new(derive(seed))
}

// Keeps a copy of a parameter that a `secretParameters` row names.
pub fn expand(prk: &[u8; 32]) -> u8 {
    let held = *prk; // $ Alert[rust/zeroize/secret-in-unwiped-local]
    held[0]
}

// Returns a copy of a parameter that a `secretParameters` row names.
pub fn expand_bare(prk: &[u8; 32]) -> [u8; 32] {
    *prk // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
}

// Keeps a copy of a parameter that no row names.
pub fn extract(salt: &[u8; 32]) -> u8 {
    let held = *salt;
    held[0]
}

// Returns a copy of a parameter that no row names.
pub fn extract_bare(salt: &[u8; 32]) -> [u8; 32] {
    *salt
}

// Keeps the bytes of a dependency key, secret by a `secretTypes` row.
pub fn exported(sk: &blst::min_pk::SecretKey) -> u8 {
    let held = sk.to_bytes(); // $ Alert[rust/zeroize/secret-in-unwiped-local]
    held[0]
}

// Returns the bytes of a dependency key, secret by a `secretTypes` row.
pub fn exported_bare(sk: &blst::min_pk::SecretKey) -> [u8; 32] {
    sk.to_bytes() // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
}
