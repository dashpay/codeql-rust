use zeroize::{Zeroize, ZeroizeOnDrop};

// Each type is a secret by a model row. The rows for its attributes are as
// `contrib/gen_srclines.py` writes them. A derive in a `cfg_attr` is not
// expanded, so the code it writes is not seen.

// Compares through a derive that a `cfg_attr` adds.
#[derive(Zeroize, ZeroizeOnDrop)]
#[cfg_attr(target_pointer_width = "64", derive(PartialEq, Eq))]
pub struct GatedEq([u8; 32]); // $ Alert

// Compares and orders through derives that a `cfg_attr` adds.
#[derive(Zeroize, ZeroizeOnDrop)]
#[cfg_attr(target_pointer_width = "64", derive(PartialEq, Eq, PartialOrd, Ord))]
pub struct GatedOrd([u8; 32]); // $ Alert

// Derives them only under a feature that the crate does not have.
#[derive(Zeroize, ZeroizeOnDrop)]
#[cfg_attr(feature = "absent", derive(PartialEq, Eq, PartialOrd, Ord))]
pub struct Absent([u8; 32]);
