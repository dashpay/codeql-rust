use zeroize::Zeroize;

// Traits named like the erasing ones, which are not them.
pub trait ZeroizeOnDrop {}

pub trait Drop {
    fn drop(&mut self);
}

// Declares an erase on drop through a marker of its own.
pub struct Marked([u8; 32]); // $ Alert

impl ZeroizeOnDrop for Marked {}

// Erases in a `drop` that nothing calls when it goes.
pub struct Unhooked([u8; 32]); // $ Alert

impl Drop for Unhooked {
    fn drop(&mut self) {
        self.0.zeroize();
    }
}
