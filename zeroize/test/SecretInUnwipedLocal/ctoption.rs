use super::escape::Key;
use core::marker::PhantomData;

// A type named like `subtle::CtOption`, which keeps nothing it is given.
pub struct CtOption<T>(PhantomData<T>);

impl<T> CtOption<T> {
    pub fn new(_value: T, _is_some: u8) -> Self {
        CtOption(PhantomData)
    }
}

// Hands the local back in a `subtle::CtOption`.
pub fn kept(key: &Key) -> subtle::CtOption<[u8; 32]> {
    let copy = key.0;
    subtle::CtOption::new(copy, subtle::Choice::from(1))
}

// Hands the local to a lookalike, which drops it.
pub fn dropped(key: &Key) -> CtOption<[u8; 32]> {
    let copy = key.0; // $ Alert
    CtOption::new(copy, 1)
}
