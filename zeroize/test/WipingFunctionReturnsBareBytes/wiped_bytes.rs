use zeroize::{Zeroize, Zeroizing};

// Erases its scratch, then hands the caller bare bytes nobody erases.
pub fn derive(seed: &[u8; 32]) -> [u8; 32] {
    let mut scratch = *seed;
    let out = scratch;
    scratch.zeroize();
    out
} // $ Alert

// Hands the caller bytes in `Zeroizing`.
pub fn derive_wrapped(seed: &[u8; 32]) -> Zeroizing<[u8; 32]> {
    let mut scratch = Zeroizing::new(*seed);
    scratch[0] ^= 1;
    scratch
}

// Erases nothing, so it makes no claim about its result.
pub fn copy(seed: &[u8; 32]) -> [u8; 32] {
    *seed
}
