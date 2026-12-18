use core::cmp::Ordering;
use core::ops::Add;
use subtle::{ConstantTimeEq, ConstantTimeGreater, ConstantTimeLess};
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
pub struct OrderedOnly([u8; 32]); // $ Alert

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

// Orders through `subtle`, and `partial_cmp` hands off to `cmp`.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedConstant(u64);

impl PartialEq for OrderedConstant {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl Eq for OrderedConstant {}

impl PartialOrd for OrderedConstant {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }

    fn lt(&self, other: &Self) -> bool {
        self.0.ct_lt(&other.0).into()
    }
}

impl Ord for OrderedConstant {
    fn cmp(&self, other: &Self) -> Ordering {
        let gt = self.0.ct_gt(&other.0).unwrap_u8();
        let lt = self.0.ct_lt(&other.0).unwrap_u8();
        (gt as i8 - lt as i8).cmp(&0)
    }
}

// The same, but it branches on what `subtle` says.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedBranching(u64); // $ Alert

impl PartialEq for OrderedBranching {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl PartialOrd for OrderedBranching {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        if self.0.ct_gt(&other.0).into() {
            Some(Ordering::Greater)
        } else if self.0.ct_lt(&other.0).into() {
            Some(Ordering::Less)
        } else {
            Some(Ordering::Equal)
        }
    }
}

// Orders its bytes by hand, which stops at the first difference.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedBytes([u8; 32]); // $ Alert

impl PartialEq for OrderedBytes {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl PartialOrd for OrderedBytes {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        let _ = self.0[0].ct_gt(&other.0[0]);
        self.0.partial_cmp(&other.0)
    }
}

// The same, but compares the bytes by a path call, beside one `ct_gt`.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedByPath([u8; 32]); // $ Alert

impl PartialEq for OrderedByPath {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl PartialOrd for OrderedByPath {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        let _ = self.0[0].ct_gt(&other.0[0]);
        PartialOrd::partial_cmp(&self.0, &other.0)
    }
}

// Orders every byte through `subtle`, but in a loop.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedLooping([u8; 4]); // $ Alert

impl PartialEq for OrderedLooping {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl PartialOrd for OrderedLooping {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        let mut gt = 0u8;
        for i in 0..4 {
            gt |= self.0[i].ct_gt(&other.0[i]).unwrap_u8();
        }
        Some(gt.cmp(&0))
    }
}

// Orders through `subtle` in `partial_cmp` itself.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedDirect(u64);

impl PartialEq for OrderedDirect {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl PartialOrd for OrderedDirect {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        let gt = self.0.ct_gt(&other.0).unwrap_u8();
        let lt = self.0.ct_lt(&other.0).unwrap_u8();
        Some((gt as i8 - lt as i8).cmp(&0))
    }
}

// Hands off to a `cmp` of its own, not to `Ord`, which orders the bytes.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedInherent([u8; 32]); // $ Alert

impl PartialEq for OrderedInherent {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl OrderedInherent {
    fn cmp(&self, other: &Self) -> Ordering {
        self.0.cmp(&other.0)
    }
}

impl PartialOrd for OrderedInherent {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

fn from(a: &[u8; 32], b: &[u8; 32]) -> Ordering {
    a.cmp(b)
}

// Orders through `subtle`, then through a helper of its own named `from`.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedConverted(u64, [u8; 32]); // $ Alert

impl PartialEq for OrderedConverted {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl PartialOrd for OrderedConverted {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        let _ = self.0.ct_gt(&other.0);
        Some(from(&self.1, &other.1))
    }
}

// Orders through `subtle`, then adds the two, which stops at a difference.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedAdded(u64, [u8; 32]); // $ Alert

impl PartialEq for OrderedAdded {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl Add for &OrderedAdded {
    type Output = u8;

    fn add(self, other: Self) -> u8 {
        (self.1 > other.1) as u8
    }
}

impl PartialOrd for OrderedAdded {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        let gt = self.0.ct_gt(&other.0).unwrap_u8();
        Some((gt + (self + other)).cmp(&0))
    }
}

// Orders through `subtle`, but its own `lt` orders the bytes.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct OrderedLess(u64, [u8; 32]); // $ Alert

impl PartialEq for OrderedLess {
    fn eq(&self, other: &Self) -> bool {
        self.0.ct_eq(&other.0).into()
    }
}

impl PartialOrd for OrderedLess {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        let gt = self.0.ct_gt(&other.0).unwrap_u8();
        let lt = self.0.ct_lt(&other.0).unwrap_u8();
        Some((gt as i8 - lt as i8).cmp(&0))
    }

    fn lt(&self, other: &Self) -> bool {
        self.1 < other.1
    }
}

// Derives its order over a field that holds the type itself.
#[derive(PartialOrd, Ord)]
pub struct OrderedChain(Option<Box<OrderedChain>>); // $ Alert

impl Zeroize for OrderedChain {
    fn zeroize(&mut self) {
        self.0 = None;
    }
}

impl PartialEq for OrderedChain {
    fn eq(&self, other: &Self) -> bool {
        (self.0.is_some() as u8).ct_eq(&(other.0.is_some() as u8)).into()
    }
}

impl Eq for OrderedChain {}

// Derives its order over a field that orders through `subtle`.
#[derive(PartialEq, Eq, PartialOrd, Ord, Zeroize, ZeroizeOnDrop)]
pub struct HoldsOrdered(OrderedConstant);

// Compares through `subtle`, written as a path call.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct ComparedByPath([u8; 32]);

impl PartialEq for ComparedByPath {
    fn eq(&self, other: &Self) -> bool {
        bool::from(ConstantTimeEq::ct_eq(&self.0[..], &other.0[..]))
    }
}
