// Its bytes sit in a `Vec`, which can reallocate and strand a copy.
pub struct OnVec(Vec<u8>); // $ Alert

// Its phrase sits in a `String`.
pub struct OnString {
    pub phrase: String,
} // $ Alert

// Its bytes sit in an array, which never moves on its own.
pub struct OnArray([u8; 32]);

// Not a secret, so its `Vec` is no concern.
pub struct Public(Vec<u8>);

pub type Bytes = Vec<u8>;

pub mod fixed {
    // Inline storage of a fixed capacity.
    pub struct Vec<const N: usize>(pub [u8; N]);
}

// Its bytes sit in a `Vec` behind an alias.
pub struct OnAlias(Bytes); // $ Alert

// Its bytes sit in a workspace type named `Vec`, which never reallocates.
pub struct OnFixed(fixed::Vec<32>);
