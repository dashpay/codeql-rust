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

pub trait Greater {
    fn ct_gt(&self, other: &Self) -> subtle::Choice;
}

impl Greater for u64 {
    fn ct_gt(&self, other: &Self) -> subtle::Choice {
        subtle::Choice::from(u8::from(self > other))
    }
}

// Orders through a `ct_gt` of its own, which no constant-time trait has.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedImpostor(u64); // $ Alert

impl PartialEq for OrderedImpostor {
    fn eq(&self, other: &Self) -> bool {
        subtle::ConstantTimeEq::ct_eq(&self.0, &other.0).into()
    }
}

impl PartialOrd for OrderedImpostor {
    fn partial_cmp(&self, other: &Self) -> Option<core::cmp::Ordering> {
        let gt = self.0.ct_gt(&other.0).unwrap_u8();
        Some(gt.cmp(&0))
    }
}

mod lattice {
    // A trait named like the constant-time one of `ctutils`, which is not it.
    pub trait CtEq {
        fn ct_eq(&self, other: &Self) -> subtle::Choice;
    }
}

// Compares through a trait of that name, which stops at the first difference.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Lookalike([u8; 32]); // $ Alert

impl lattice::CtEq for Lookalike {
    fn ct_eq(&self, other: &Self) -> subtle::Choice {
        subtle::Choice::from((self.0 == other.0) as u8)
    }
}

impl PartialEq for Lookalike {
    fn eq(&self, other: &Self) -> bool {
        lattice::CtEq::ct_eq(self, other).into()
    }
}
