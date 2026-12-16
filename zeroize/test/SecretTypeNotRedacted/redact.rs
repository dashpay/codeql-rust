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
pub struct Forwarding(Redacted); // $ SPURIOUS: Alert

// Offers only `Zeroize`, a container for public and secret values alike, so
// only the erase rules cover it.
#[derive(Debug, PartialEq, Zeroize)]
pub struct Poly([u16; 256]); // $ SPURIOUS: Alert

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
