// A declared secret with nothing erasing it.
pub struct Bare([u8; 32]); // $ Alert

pub type Limbs = [u64; 4];

pub mod fixed {
    // Inline storage of a fixed capacity.
    pub struct Vec<const N: usize>(pub [u8; N]);

    // Named as the `zeroize` wrapper is, and erases nothing.
    pub struct Zeroizing<T>(pub T);
}

// An array behind an alias.
pub struct AliasedBare(Limbs); // $ Alert

// Holds a target in a workspace type named `Zeroizing`.
pub struct InNamesake(fixed::Zeroizing<Bare>); // $ Alert

pub type Shared<T> = Option<T>;
pub type Lent<T> = &'static T;
pub type Held = Option<Bare>;

// An array in a carrier behind an alias that takes it.
pub struct AliasedCarrier(Shared<[u8; 32]>); // $ Alert

// A borrow behind an alias, which owns nothing.
pub struct AliasedBorrow(Lent<[u8; 32]>);

// Holds a target in a carrier that an alias spells out.
pub struct InAlias(Held); // $ Alert
