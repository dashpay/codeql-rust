use super::compare::{Constant, Derived};

// Each type derives `PartialEq` and is a secret by a model row.

#[derive(PartialEq)]
pub struct InVec(Vec<u8>); // $ Alert

#[derive(PartialEq)]
pub struct InOption(Option<[u8; 32]>); // $ Alert

#[derive(PartialEq)]
pub struct InBox(Box<[u8; 32]>); // $ Alert

#[derive(PartialEq)]
pub struct InTuple(([u8; 16], [u8; 16])); // $ Alert

#[derive(PartialEq)]
pub enum InEnum {
    Short([u8; 16]),
    Long([u8; 32]),
} // $ Alert

// Holds a dependency type that no row clears.
#[derive(PartialEq)]
pub struct InHybrid(hybrid_array::Array<u8, hybrid_array::sizes::U32>); // $ Alert

// Holds a dependency type that a row clears.
#[derive(PartialEq)]
pub struct InUint(crypto_bigint::U256);

#[derive(PartialEq)]
pub struct Generic<T>(T);

// Hands its bytes to a wrapper that compares whatever it is given.
#[derive(PartialEq)]
pub struct InGeneric(Generic<[u8; 32]>); // $ Alert

// Carries a workspace type that compares field by field.
#[derive(PartialEq)]
pub struct InCarrier(Option<Derived>); // $ Alert

// Carries a workspace type that compares in constant time.
#[derive(PartialEq)]
pub struct ConstantInCarrier(Option<Constant>);

// Compares a scalar, which takes one instruction.
#[derive(PartialEq)]
pub struct Scalar(u128);

#[derive(PartialEq, PartialOrd)]
pub struct OrderedInOption(Option<[u8; 32]>); // $ Alert
