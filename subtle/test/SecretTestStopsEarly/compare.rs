use subtle::ConstantTimeEq;
use zeroize::{Zeroize, ZeroizeOnDrop};

// Its derived `eq` compares bytes with `==`, which is for another rule.
#[derive(PartialEq, Eq, Zeroize, ZeroizeOnDrop)]
pub struct Derived([u8; 32]);

#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Constant([u8; 32]);

impl Constant {
    // Stops at the first non-zero byte.
    pub fn is_null(&self) -> bool {
        self.0.iter().all(|b| *b == 0)
    } // $ Alert

    // Compares bytes with `==`, which is `memcmp`.
    pub fn matches(&self, other: &[u8; 32]) -> bool {
        self.0 == *other
    } // $ Alert

    // Decides through `subtle`.
    pub fn is_null_ct(&self) -> bool {
        self.0.ct_eq(&[0u8; 32]).into()
    }

    // Decides through `subtle`, and with `all` beside it.
    pub fn is_weak(&self, other: &[u8; 32]) -> bool {
        bool::from(self.0.ct_eq(other)) | self.0.iter().all(|b| *b == 0)
    } // $ Alert

    // A length is public.
    pub fn is_long(&self) -> bool {
        self.0.len() > 16
    }
}
