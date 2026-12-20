use zeroize::Zeroizing;

// Derives a key, secret by a `secretValues` row.
pub fn derive(seed: u8) -> [u8; 32] {
    [seed; 32]
}

// Derives public bytes the same way.
pub fn expand(seed: u8) -> [u8; 32] {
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

// Keeps public bytes.
pub fn expanded(seed: u8) -> u8 {
    let held = expand(seed);
    held[0]
}

// Keeps the bytes of a dependency key, secret by a `secretTypes` row.
pub fn exported(sk: &blst::min_pk::SecretKey) -> u8 {
    let held = sk.to_bytes(); // $ Alert
    held[0]
}

// Keeps them in `Zeroizing`.
pub fn exported_wrapped(sk: &blst::min_pk::SecretKey) -> u8 {
    let held = Zeroizing::new(sk.to_bytes());
    held[0]
}

// Keeps the bytes of the public key, which an `ignoreTypes` row would clear.
pub fn exported_public(sk: &blst::min_pk::SecretKey) -> u8 {
    let held = sk.sk_to_pk().to_bytes(); // $ SPURIOUS: Alert
    held[0]
}
