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
