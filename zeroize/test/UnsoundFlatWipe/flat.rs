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

use zeroize::zeroize_flat_type as flatten;

// Erasing through a renamed import.
pub fn renamed(limbs: &mut [u64; 4]) {
    unsafe { flatten(limbs) }; // $ Alert
}

mod own {
    // A workspace function that shares the name.
    pub unsafe fn zeroize_flat_type<T>(_: &mut T) {}
}

// Calls the workspace function, not the dependency's.
pub fn lookalike(limbs: &mut [u64; 4]) {
    unsafe { own::zeroize_flat_type(limbs) };
}
