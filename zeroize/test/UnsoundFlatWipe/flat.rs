use zeroize::zeroize_flat_type;

// Plain data, erased as `self` from its own `Drop`, the one sound use.
pub struct Plain {
    pub limbs: [u64; 4],
    pub flag: u8,
}

impl Drop for Plain {
    fn drop(&mut self) {
        unsafe { zeroize_flat_type(self) };
    }
}

// An `Option` may not survive being zeroed.
pub struct Tagged {
    pub limbs: Option<[u64; 4]>,
}

impl Drop for Tagged {
    fn drop(&mut self) {
        unsafe { zeroize_flat_type(self) }; // $ Alert
    }
}

// Erasing a value that is not `self`.
pub fn elsewhere(limbs: &mut [u64; 4]) {
    unsafe { zeroize_flat_type(limbs) }; // $ Alert
}
