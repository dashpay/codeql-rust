use core::fmt;
use zeroize::{Zeroize, ZeroizeOnDrop};

// A secret by a model row alone, which cannot be printed at all.
pub struct Bare([u8; 32]); // $ Alert

// Prints its bytes.
#[derive(Debug, Zeroize, ZeroizeOnDrop)]
pub struct Printed([u8; 32]); // $ Alert

// Cannot be printed at all, which the rule asks for by hand.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Unprinted([u8; 32]); // $ Alert

// Derives `Debug` over a field that redacts, which prints nothing.
#[derive(Debug, Zeroize, ZeroizeOnDrop)]
pub struct Forwarding(Redacted);

// Offers only `Zeroize`, a container for public and secret values alike, so
// only the erase rules cover it.
#[derive(Debug, PartialEq, Zeroize)]
pub struct Poly([u16; 256]);

// Redacts by hand.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Redacted([u8; 32]);

impl fmt::Debug for Redacted {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Redacted(..)")
    }
}

// Holds a target, so it is secret too.
pub struct HoldsRedacted {
    pub inner: Redacted,
    pub id: u32,
} // $ Alert

// Holds a target inside a carrier.
pub struct HoldsBare(Option<Bare>); // $ Alert

// Holds it one level further down.
pub struct Outer {
    pub middle: HoldsBare,
} // $ Alert

// Carries targets in a tuple and an array.
pub struct Carried((Redacted, u8), [Bare; 2]); // $ Alert

// Not a target and holds none.
pub struct Public([u8; 32]);

pub type Lent<T> = &'static T;

// Borrows a target, directly and through an alias.
pub struct Borrows(&'static Bare); // $ Alert
pub struct BorrowsAliased(Lent<Bare>); // $ Alert

// Offers `Zeroize`, and is kept in `Zeroizing` by the type below.
#[derive(Debug, Zeroize)]
pub struct Seed([u8; 64]); // $ Alert

pub struct Wallet {
    pub seed: zeroize::Zeroizing<Seed>,
}

// Offers `Zeroize`, and keeps its bytes in a type that erases them.
#[derive(Debug, Zeroize)]
pub struct Keeps(zeroize::Zeroizing<[u8; 32]>); // $ Alert

// Offers `Zeroize`, and has a `Drop` of its own.
#[derive(Debug, Zeroize)]
pub struct DropsByHand([u8; 32]); // $ Alert

impl Drop for DropsByHand {
    fn drop(&mut self) {
        self.wipe();
    }
}

impl DropsByHand {
    fn wipe(&mut self) {
        self.0.zeroize();
    }
}

// Offers `Zeroize`, and holds the type above, which keeps its bytes erased.
#[derive(Debug, Zeroize)]
pub struct HoldsKeeps {
    pub inner: Keeps,
    pub raw: [u8; 32],
} // $ Alert

// Offers `Zeroize`, and is only ever put in `Zeroizing` by a function.
#[derive(Debug, Zeroize)]
pub struct Staged([u8; 32]); // $ Alert

pub fn stage(bytes: [u8; 32]) -> u8 {
    let staged = zeroize::Zeroizing::new(Staged(bytes));
    staged.0[0]
}

#[derive(Debug, Zeroize)]
pub struct Handed([u8; 32]); // $ Alert

pub fn hand(bytes: [u8; 32]) -> zeroize::Zeroizing<Handed> {
    zeroize::Zeroizing::new(Handed(bytes))
}

// Borrows a target that redacts, so prints nothing of it.
#[derive(Debug)]
pub struct Signer<'a> {
    pub key: &'a Redacted,
}

// Borrows a target that prints.
#[derive(Debug)]
pub struct PrintingSigner<'a> {
    pub key: &'a Printed,
} // $ Alert
