use zeroize::{Zeroize, ZeroizeOnDrop};

// Each type is a secret by a model row. The rows for its attributes are as
// `contrib/gen_srclines.py` writes them, unless a comment says otherwise.

// Erases on drop through a derive that a `cfg_attr` adds.
#[cfg_attr(unix, derive(Zeroize, ZeroizeOnDrop))]
pub struct Gated([u8; 32]);

// The same, over several lines.
#[cfg_attr(
    unix,
    derive(Zeroize, ZeroizeOnDrop)
)]
pub struct Spread([u8; 32]);

// Says in a comment what it does not derive, in a row of an older generator.
#[derive(Zeroize)] // not ZeroizeOnDrop: callers erase
pub struct Commented([u8; 32]); // $ Alert

// Names the derive in a comment only, in a row of an older generator.
#[cfg_attr(unix, derive(Zeroize))] // or ZeroizeOnDrop
pub struct CommentedGate([u8; 32]); // $ Alert

// Names the derive outside a `derive`.
#[cfg_attr(unix, doc = "derive(ZeroizeOnDrop)", derive(Zeroize))]
pub struct Documented([u8; 32]); // $ Alert
