use subtle::ConstantTimeEq;
use lattice::CtEq as _;
use zeroize::{Zeroize, ZeroizeOnDrop};

// Compares field by field and stops at the first mismatch.
#[derive(PartialEq, Eq, Zeroize, ZeroizeOnDrop)]
pub struct Derived([u8; 32]); // $ Alert

// Derives `PartialEq` over a field that compares in constant time.
#[derive(PartialEq, Zeroize, ZeroizeOnDrop)]
pub struct HoldsConstant(Constant);

fn fixed_time_eq(a: &[u8], b: &[u8]) -> bool {
    a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

// Compares through a crate's own constant-time helper.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Fixed([u8; 32]);

impl PartialEq for Fixed {
    fn eq(&self, other: &Self) -> bool {
        fixed_time_eq(&self.0, &other.0)
    }
}

fn compare_const(a: &[u8; 32], b: &[u8; 32]) -> bool {
    let mut acc = 0u8;
    for i in 0..32 {
        acc |= a[i] ^ b[i];
    }
    unsafe { core::ptr::read_volatile(&acc) == 0 }
}

// Compares through a crate's own helper that folds and reads back volatile.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Volatile([u8; 32]);

impl PartialEq for Volatile {
    fn eq(&self, other: &Self) -> bool {
        compare_const(&self.0, &other.0)
    }
}

// Compares in constant time.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Constant([u8; 32]);

impl PartialEq for Constant {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

// Compares in constant time, but orders field by field.
#[derive(PartialOrd, Ord, Zeroize, ZeroizeOnDrop)]
pub struct OrderedOnly([u8; 32]); // $ MISSING: Alert

impl PartialEq for OrderedOnly {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl Eq for OrderedOnly {}

// Hints the optimiser, then compares bytes with `==`.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Hinted([u8; 32]); // $ Alert

impl PartialEq for Hinted {
    fn eq(&self, other: &Self) -> bool {
        core::hint::black_box(0u8);
        self.0 == other.0
    }
}

// Compares a key through `subtle`, and a tag with `==` beside it.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Beside {
    pub key: [u8; 32],
    pub tag: [u8; 16],
} // $ Alert

impl PartialEq for Beside {
    fn eq(&self, other: &Self) -> bool {
        bool::from(self.key.ct_eq(&other.key)) & (self.tag == other.tag)
    }
}

// The same, where the tag is compared only once the key is equal.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Then([u8; 32]); // $ Alert

impl PartialEq for Then {
    fn eq(&self, other: &Self) -> bool {
        let same = bool::from(self.0.ct_eq(&other.0));
        same && self.0[0] == other.0[0]
    }
}

// Compares both halves through `subtle`.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Halves {
    pub low: [u8; 16],
    pub high: [u8; 16],
}

impl PartialEq for Halves {
    fn eq(&self, other: &Self) -> bool {
        bool::from(self.low.ct_eq(&other.low)) & (self.high.ct_eq(&other.high).unwrap_u8() == 1)
    }
}

mod lattice {
    use subtle::Choice;

    // A constant-time trait of another crate, under the name `ctutils` uses.
    pub trait CtEq {
        fn ct_eq(&self, other: &Self) -> Choice;
    }
}

// Compares through a constant-time trait other than `subtle`'s.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Lattice([u8; 32]);

impl lattice::CtEq for Lattice {
    fn ct_eq(&self, other: &Self) -> subtle::Choice {
        ConstantTimeEq::ct_eq(&self.0[..], &other.0[..])
    }
}

impl PartialEq for Lattice {
    fn eq(&self, other: &Self) -> bool {
        self.ct_eq(other).into()
    }
}

// Compares through `subtle`, written as a path call.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct ComparedByPath([u8; 32]);

impl PartialEq for ComparedByPath {
    fn eq(&self, other: &Self) -> bool {
        bool::from(ConstantTimeEq::ct_eq(&self.0[..], &other.0[..]))
    }
}
