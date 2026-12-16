use subtle::ConstantTimeEq;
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
