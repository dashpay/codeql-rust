use subtle::ConstantTimeEq;
use zeroize::{Zeroize, ZeroizeOnDrop};

// Compares through a `ct_eq` of its own, which is no constant-time trait's.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Impostor([u8; 32]); // $ Alert

impl Impostor {
    fn ct_eq(&self, other: &Self) -> subtle::Choice {
        subtle::Choice::from(u8::from(self.0 == other.0))
    }
}

impl PartialEq for Impostor {
    fn eq(&self, other: &Self) -> bool {
        self.ct_eq(other).into()
    }
}

// Compares through `subtle`, which a `ct_eq` of the workspace hides from an
// unresolved call.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Shadowed([u8; 32]); // $ SPURIOUS: Alert

impl PartialEq for Shadowed {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}
