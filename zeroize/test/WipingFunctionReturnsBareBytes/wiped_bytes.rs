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

fn scrub(buf: &mut [u8; 32]) {
    buf.zeroize();
}

// Erases its scratch through a helper, then returns bare bytes.
pub fn derive_helped(seed: &[u8; 32]) -> [u8; 32] {
    let mut scratch = *seed;
    let out = scratch;
    scrub(&mut scratch);
    out
} // $ Alert

// Overwrites its scratch by a volatile write, then returns bare bytes.
pub fn derive_overwritten(seed: &[u8; 32]) -> [u8; 32] {
    let mut scratch = *seed;
    let out = scratch;
    unsafe { core::ptr::write_volatile(&mut scratch, [0u8; 32]) };
    out
} // $ Alert

// Clears a flag, which is no scratch, and returns public bytes.
pub fn acknowledge() -> [u8; 4] {
    let mut pending = 1u8;
    unsafe { core::ptr::write_volatile(&mut pending, 0) };
    [pending, 2, 3, 4]
}
