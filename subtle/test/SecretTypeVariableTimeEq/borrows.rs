use super::compare::{Constant, Derived, OrderedBranching, OrderedConstant};

// Each type holds a secret by reference, so is secret too. A reference
// compares and orders as what it points to.

// Compares a key that compares in constant time.
#[derive(PartialEq)]
pub struct Signer<'a> {
    pub key: &'a Constant,
}

// Compares a key that stops at the first byte that differs.
#[derive(PartialEq)]
pub struct DerivedSigner<'a> {
    pub key: &'a Derived,
} // $ Alert

// Orders a key that orders in constant time.
#[derive(PartialEq, Eq, PartialOrd, Ord)]
pub struct OrderedSigner<'a> {
    pub key: &'a OrderedConstant,
}

// Orders a key that branches.
#[derive(PartialEq, PartialOrd)]
pub struct BranchingSigner<'a> {
    pub key: &'a OrderedBranching,
} // $ Alert

// Compares a pointer, which is its address and not what it points to.
#[derive(PartialEq)]
pub struct Pointing {
    pub key: *const Constant,
} // $ Alert
