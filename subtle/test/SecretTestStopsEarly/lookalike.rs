use zeroize::{Zeroize, ZeroizeOnDrop};

// A trait named like `PartialEq`, which `==` does not use.
pub trait PartialEq {
    fn eq(&self, other: &Self) -> bool;
}

// Answers a yes/no question about its bytes with `==`, under a name that the
// equality rule does not take.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Unequal([u8; 32]);

impl PartialEq for Unequal {
    fn eq(&self, other: &Self) -> bool {
        self.0 == other.0
    } // $ Alert
}
