use zeroize::{Zeroize, ZeroizeOnDrop};

// A trait named like `PartialEq`, which `==` does not use.
pub trait PartialEq {
    fn eq(&self, other: &Self) -> bool;
}

// Cannot be compared with `==`, so its `eq` is for another rule.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Unequal([u8; 32]);

impl PartialEq for Unequal {
    fn eq(&self, other: &Self) -> bool {
        self.0 == other.0
    }
}
