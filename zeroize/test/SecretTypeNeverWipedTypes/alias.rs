use super::types::Bare;
use zeroize::{Zeroize, ZeroizeOnDrop, Zeroizing};

pub type Maybe<T> = Option<T>;
pub type Chained = Maybe<Bare>;
pub type Protected<T> = Option<Zeroizing<T>>;
pub type Block<T> = [T; 32];
pub type Grid<T> = [Block<T>; 2];

// Holds a target that an alias hands to another alias.
pub struct InChain(Chained); // $ Alert

// Holds an array that its alias puts in `Zeroizing`.
pub struct InProtected(Protected<[u8; 32]>);

// Holds an array of what its alias is given.
pub struct InBlock(Block<u8>); // $ Alert

pub struct InGrid(Grid<u64>); // $ Alert

#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Erasing([u8; 4]);

// Holds an array of elements that erase themselves.
pub struct ErasingBlock(Block<Erasing>);
