use super::compare::Constant;
use core::marker::PhantomData;
use std::ffi::CString;

// Each type is a secret by a model row and does what the rule cannot clear.

// Compares slices taken by a range.
pub struct Ranged([u8; 32]); // $ Alert

impl PartialEq for Ranged {
    fn eq(&self, other: &Self) -> bool {
        &self.0[..16] == &other.0[..16] && &self.0[16..] == &other.0[16..]
    }
}

extern "C" {
    fn memcmp(a: *const u8, b: *const u8, n: usize) -> i32;
}

// Calls a foreign function.
pub struct Foreign([u8; 32]); // $ Alert

impl PartialEq for Foreign {
    fn eq(&self, other: &Self) -> bool {
        unsafe { memcmp(self.0.as_ptr(), other.0.as_ptr(), 32) == 0 }
    }
}

pub trait Same {
    fn same(&self, other: &[u8; 32]) -> bool;
}

impl Same for [u8; 32] {
    fn same(&self, other: &[u8; 32]) -> bool {
        self == other
    }
}

// Calls through a trait object and a function pointer.
pub struct Dynamic([u8; 32]); // $ Alert

impl PartialEq for Dynamic {
    fn eq(&self, other: &Self) -> bool {
        let same: &dyn Same = &self.0;
        same.same(&other.0)
    }
}

pub struct Pointed([u8; 32]); // $ Alert

impl PartialEq for Pointed {
    fn eq(&self, other: &Self) -> bool {
        let same: fn(&[u8; 32], &[u8; 32]) -> bool = <[u8; 32] as PartialEq>::eq;
        same(&self.0, &other.0)
    }
}

fn check(a: &[u8; 32], b: &[u8; 32]) -> Result<(), ()> {
    for i in 0..32 {
        if a[i] != b[i] {
            return Err(());
        }
    }
    Ok(())
}

// Leaves the loop to a helper that returns a `Result`.
pub struct Checked([u8; 32]); // $ Alert

impl PartialEq for Checked {
    fn eq(&self, other: &Self) -> bool {
        check(&self.0, &other.0).is_ok()
    }
}

// Leaves a loop on a difference it never compares with `==`.
pub struct Xored([u8; 32]); // $ Alert

impl PartialEq for Xored {
    fn eq(&self, other: &Self) -> bool {
        for i in 0..32 {
            if self.0[i] ^ other.0[i] != 0 {
                return false;
            }
        }
        true
    }
}

// Keeps the answer in a flag that ends the loop.
pub struct Flagging([u8; 32]); // $ Alert

impl PartialEq for Flagging {
    fn eq(&self, other: &Self) -> bool {
        let mut same = true;
        let mut i = 0;
        while same && i < 32 {
            same = self.0[i] == other.0[i];
            i += 1;
        }
        same
    }
}

#[derive(PartialEq)]
pub struct Element(u64);

// Compares field by field through a workspace scalar.
#[derive(PartialEq)]
pub struct Extension {
    pub real: Element,
    pub imaginary: Element,
} // $ Alert

// Picks the second comparison by the first.
pub struct Picking {
    pub low: u64,
    pub high: u64,
} // $ Alert

impl PartialEq for Picking {
    fn eq(&self, other: &Self) -> bool {
        if self.low != other.low { false } else { self.high == other.high }
    }
}

// Compares a string of the standard library that takes no argument.
#[derive(PartialEq)]
pub struct InCString(CString); // $ Alert

// Holds a marker for storage, and no storage.
#[derive(PartialEq)]
pub struct Marked(Constant, PhantomData<[u8; 32]>);

// Counts up to a length, and folds what it reads.
pub struct Measured([u8; 32]); // $ SPURIOUS: Alert

impl PartialEq for Measured {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        let mut i = 0;
        while i < self.0.len() {
            acc |= self.0[i] ^ other.0[i];
            i += 1;
        }
        acc == 0
    }
}

// Folds comparisons, whose operands inference leaves untyped.
pub struct Folded([u8; 32]); // $ SPURIOUS: Alert

impl PartialEq for Folded {
    fn eq(&self, other: &Self) -> bool {
        self.0.iter().zip(other.0.iter()).fold(1u8, |acc, (a, b)| acc & u8::from(a == b)) == 1
    }
}

// Takes bytes out of its storage and compares them as a tuple.
pub struct Unpacked([u8; 2]); // $ Alert

impl PartialEq for Unpacked {
    fn eq(&self, other: &Self) -> bool {
        (self.0[0], self.0[1]) == (other.0[0], other.0[1])
    }
}

#[derive(Clone, Copy)]
pub struct Word(u8);

impl core::ops::BitXor for Word {
    type Output = u8;

    fn bitxor(self, other: Word) -> u8 {
        if self.0 == other.0 { 0 } else { 1 }
    }
}

// Folds with an operator of the workspace, which may branch.
pub struct Overloaded([Word; 4]); // $ Alert

impl PartialEq for Overloaded {
    fn eq(&self, other: &Self) -> bool {
        self.0.iter().zip(other.0.iter()).fold(0u8, |acc, (x, y)| acc | (*x ^ *y)) == 0
    }
}

// Is compared by another type, in an `eq` of its own.
pub struct Reversed([u8; 32]); // $ Alert

impl PartialEq for Reversed {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 0..32 {
            acc |= self.0[i] ^ other.0[i];
        }
        acc == 0
    }
}

impl PartialEq<Reversed> for [u8; 32] {
    fn eq(&self, other: &Reversed) -> bool {
        *self == other.0
    }
}

#[cfg(not(windows))]
fn same(a: &[u8; 32], b: &[u8; 32]) -> bool {
    a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

#[cfg(windows)]
fn same(a: &[u8; 32], b: &[u8; 32]) -> bool {
    a == b
}

// Calls a helper that another platform swaps for one that stops early.
pub struct Swapped([u8; 32]); // $ Alert

impl PartialEq for Swapped {
    fn eq(&self, other: &Self) -> bool {
        same(&self.0, &other.0)
    }
}

// Compares two keys in turn, each in constant time.
#[derive(PartialEq)]
pub struct Pair {
    pub signing: Constant,
    pub chain: Constant,
} // $ Alert

// Gathers differences in a loop of its own.
pub struct Gathered([u8; 32]);

impl PartialEq for Gathered {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for (x, y) in self.0.iter().zip(other.0.iter()) {
            acc |= x ^ y;
        }
        acc == 0
    }
}

pub trait Compare {
    fn same_as(a: &[u8; 32], b: &[u8; 32]) -> bool {
        a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
    }
}

pub struct Early;

impl Compare for Early {
    fn same_as(a: &[u8; 32], b: &[u8; 32]) -> bool {
        a == b
    }
}

// Calls a default of a trait, in whose place an impl may run.
pub struct Defaulted<C>([u8; 32], PhantomData<C>); // $ Alert

impl<C: Compare> PartialEq for Defaulted<C> {
    fn eq(&self, other: &Self) -> bool {
        C::same_as(&self.0, &other.0)
    }
}

macro_rules! bytes {
    () => {
        [u8; 32]
    };
}

// Carries a type that a macro writes, which does not resolve.
#[derive(PartialEq)]
pub struct Expanded(Option<bytes!()>); // $ Alert

// Holds itself, so it compares one link after another.
#[derive(PartialEq)]
pub enum Links {
    End,
    Link(Box<Links>),
} // $ Alert

// Keeps one of two limbs in a wrapper.
#[derive(PartialEq)]
pub struct Wrapped {
    pub low: u64,
    pub high: Element,
} // $ Alert

pub struct Trimmed([u8; 32]);

impl core::ops::Deref for Trimmed {
    type Target = [u8];

    fn deref(&self) -> &[u8] {
        let end = self.0.iter().position(|b| *b == 0).unwrap_or(32);
        &self.0[..end]
    }
}

fn folded(a: &[u8], b: &[u8]) -> bool {
    a.iter().zip(b).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
}

// Hands a helper what its own `deref` cuts short.
pub struct Cut(Trimmed); // $ Alert

impl PartialEq for Cut {
    fn eq(&self, other: &Self) -> bool {
        folded(&self.0, &other.0)
    }
}

// Compares as many bytes as the other side has, which may be none.
pub struct Open([u8; 32]); // $ Alert

impl PartialEq<[u8]> for Open {
    fn eq(&self, other: &[u8]) -> bool {
        self.0.iter().zip(other.iter()).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
    }
}

// The same, through a helper that takes slices.
pub struct Lent([u8; 32]); // $ Alert

impl PartialEq<[u8]> for Lent {
    fn eq(&self, other: &[u8]) -> bool {
        folded(&self.0, other)
    }
}

// Counts to the length of the other side.
pub struct Matched([u8; 32]); // $ Alert

impl PartialEq<[u8]> for Matched {
    fn eq(&self, other: &[u8]) -> bool {
        let mut acc = 0u8;
        for i in 0..other.len() {
            acc |= self.0[i] ^ other[i];
        }
        acc == 0
    }
}

// Counts to half of what it holds.
pub struct Stale([u8; 32]); // $ Alert

impl PartialEq for Stale {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 0..16 {
            acc |= self.0[i] ^ other.0[i];
        }
        acc == 0
    }
}

const SIZE: usize = 32;

// Counts to the constant that its array is sized by.
pub struct Sized([u8; SIZE]);

impl PartialEq for Sized {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 0..SIZE {
            acc |= self.0[i] ^ other.0[i];
        }
        acc == 0
    }
}

// Has its `eq` in a file that a `cfg` picks.
pub struct Picked(pub [u8; 32]); // $ Alert

#[cfg(not(windows))]
mod careful;

// Counts to the length of another field, which is shorter.
pub struct Beside {
    pub key: [u8; 32],
    pub tag: [u8; 16],
} // $ Alert

impl PartialEq for Beside {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 0..self.tag.len() {
            acc |= self.key[i] ^ other.key[i];
        }
        acc == 0
    }
}

pub mod tag {
    pub const SIZE: usize = 16;
}

// Counts to a constant that only shares its name with the length.
pub struct Namesake([u8; SIZE]); // $ Alert

impl PartialEq for Namesake {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 0..tag::SIZE {
            acc |= self.0[i] ^ other.0[i];
        }
        acc == 0
    }
}

// Starts ten bytes in.
pub struct Late([u8; 32]); // $ Alert

impl PartialEq for Late {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 10..32 {
            acc |= self.0[i] ^ other.0[i];
        }
        acc == 0
    }
}

// Counts to its own length.
pub struct Lengthy([u8; 32]);

impl PartialEq for Lengthy {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 0..self.0.len() {
            acc |= self.0[i] ^ other.0[i];
        }
        acc == 0
    }
}

// Pairs a field with a shorter one, so only half of it is looked at.
pub struct Uneven {
    pub key: [u8; 32],
    pub tag: [u8; 16],
} // $ Alert

impl PartialEq for Uneven {
    fn eq(&self, other: &Self) -> bool {
        self.key.iter().zip(other.tag.iter()).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
    }
}

// The same, through a helper that takes slices.
pub struct UnevenLent {
    pub key: [u8; 32],
    pub tag: [u8; 16],
} // $ Alert

impl PartialEq for UnevenLent {
    fn eq(&self, other: &Self) -> bool {
        folded(&self.key, &other.tag)
    }
}

// The same, by counting to the length of the shorter one.
pub struct UnevenCounted {
    pub key: [u8; 32],
    pub tag: [u8; 16],
} // $ Alert

impl PartialEq for UnevenCounted {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        for i in 0..16 {
            acc |= self.tag[i] ^ other.key[i];
        }
        acc == 0
    }
}

// Is compared with bare bytes of the same length.
pub struct WithBytes([u8; 32]);

impl PartialEq<[u8; 32]> for WithBytes {
    fn eq(&self, other: &[u8; 32]) -> bool {
        self.0.iter().zip(other.iter()).fold(0u8, |acc, (x, y)| acc | (x ^ y)) == 0
    }
}

// Has a variant that compares in constant time, and one that does not.
#[derive(PartialEq)]
pub enum Mixed {
    Careful(WithSelf),
    Raw([u8; 32]),
} // $ Alert

pub struct WithSelf([u8; 32]);

impl PartialEq for WithSelf {
    fn eq(&self, other: &Self) -> bool {
        folded(&self.0, &other.0)
    }
}

// Has only a variant that compares in constant time, beside an empty one.
#[derive(PartialEq)]
pub enum Uniform {
    Careful(WithSelf),
    Empty,
}

// Hands a helper two slices, which may differ in length.
pub struct Sliced<'a>(&'a [u8]); // $ Alert

impl PartialEq for Sliced<'_> {
    fn eq(&self, other: &Self) -> bool {
        folded(self.0, other.0)
    }
}

// Is compared with one of another length, through the same field.
pub struct Across<const N: usize>([u8; N]); // $ Alert

impl<const N: usize, const M: usize> PartialEq<Across<M>> for Across<N> {
    fn eq(&self, other: &Across<M>) -> bool {
        folded(&self.0, &other.0)
    }
}

// Is compared with its own length alone.
pub struct Within<const N: usize>([u8; N]);

impl<const N: usize> PartialEq for Within<N> {
    fn eq(&self, other: &Self) -> bool {
        folded(&self.0, &other.0)
    }
}

// The same as `Across`, through a field that borrows its array.
pub struct AcrossBorrowed<const N: usize>(&'static [u8; N]); // $ Alert

impl<const N: usize, const M: usize> PartialEq<AcrossBorrowed<M>> for AcrossBorrowed<N> {
    fn eq(&self, other: &AcrossBorrowed<M>) -> bool {
        folded(self.0, other.0)
    }
}
