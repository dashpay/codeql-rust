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

pub struct Bytes32(pub [u8; 32]);

// Holds storage in a workspace wrapper that is not itself declared.
pub struct InWrapper(Bytes32); // $ Alert

// Holds an array in a workspace type named `Vec`.
pub struct OnFixed(fixed::Vec<32>); // $ Alert

pub struct Flag(pub bool);

#[derive(zeroize::Zeroize, zeroize::ZeroizeOnDrop)]
pub struct Erasing([u8; 32]);

// Holds a flag in a workspace wrapper beside its secret.
pub struct Flagged {
    pub key: Erasing,
    pub flag: Flag,
}

// Its only field is a scalar.
pub struct ScalarOnly(u128); // $ Alert

// Its limbs are scalars, two of them in a carrier.
pub struct ScalarLimbs {
    pub low: u64,
    pub high: Option<(u64, u64)>,
} // $ Alert

// Holds scalars beside a secret that erases itself.
pub struct Labelled<T> {
    pub key: Erasing,
    pub id: u32,
    pub expiry: Option<u64>,
    pub tag: core::marker::PhantomData<T>,
}
