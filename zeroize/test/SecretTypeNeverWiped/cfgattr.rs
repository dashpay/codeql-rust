use zeroize::{Zeroize, ZeroizeOnDrop};

// Each type is a secret by a model row. The rows for its attributes are as
// `contrib/gen_srclines.py` writes them, unless a comment says otherwise.

// Erases on drop through a derive that a `cfg_attr` adds.
#[cfg_attr(target_pointer_width = "64", derive(Zeroize, ZeroizeOnDrop))]
pub struct Gated([u8; 32]);

// The same, over several lines.
#[cfg_attr(
    target_pointer_width = "64",
    derive(Zeroize, ZeroizeOnDrop)
)]
pub struct Spread([u8; 32]);

// Says in a comment what it does not derive, in a row of an older generator.
#[derive(Zeroize)] // not ZeroizeOnDrop: callers erase
pub struct Commented([u8; 32]); // $ Alert

// Names the derive in a comment only, in a row of an older generator.
#[cfg_attr(target_pointer_width = "64", derive(Zeroize))] // or ZeroizeOnDrop
pub struct CommentedGate([u8; 32]); // $ Alert

// Names the derive outside a `derive`.
#[cfg_attr(target_pointer_width = "64", doc = "derive(ZeroizeOnDrop)", derive(Zeroize))]
pub struct Documented([u8; 32]); // $ Alert

// Derives only under a feature that the crate does not have.
#[cfg_attr(feature = "absent", derive(Zeroize, ZeroizeOnDrop))]
pub struct Absent([u8; 32]); // $ Alert

// Derives under an option that the crate has.
#[cfg_attr(target_pointer_width = "64", derive(Zeroize, ZeroizeOnDrop))]
pub struct Wide([u8; 32]);

// Derives under any of a set of options, one of which the crate has.
#[cfg_attr(any(feature = "absent", target_pointer_width = "64"), derive(Zeroize, ZeroizeOnDrop))]
pub struct Either([u8; 32]);

// Names the derive in a string that escapes its quotes.
#[cfg_attr(target_pointer_width = "64", doc = "not \"derive(ZeroizeOnDrop)\"", derive(Zeroize))]
pub struct Escaped([u8; 32]); // $ Alert

// Derives the erase on drop in a nested `cfg_attr` that is off.
#[cfg_attr(
    target_pointer_width = "64",
    derive(Zeroize),
    cfg_attr(feature = "absent", derive(ZeroizeOnDrop))
)]
pub struct NestedOff([u8; 32]); // $ Alert

// The same, in one that is on.
#[cfg_attr(
    target_pointer_width = "64",
    derive(Zeroize),
    cfg_attr(target_pointer_width = "64", derive(ZeroizeOnDrop))
)]
pub struct NestedOn([u8; 32]);

// Derives only in a nested `cfg_attr`.
#[cfg_attr(target_pointer_width = "64", cfg_attr(true, derive(Zeroize, ZeroizeOnDrop)))]
pub struct NestedOnly([u8; 32]);

// Derives the erase on drop in a second `derive`.
#[cfg_attr(target_pointer_width = "64", derive(Zeroize), derive(ZeroizeOnDrop))]
pub struct Twice([u8; 32]);

// Derives under the negation of an option that the crate has.
#[cfg_attr(not(target_pointer_width = "64"), derive(Zeroize, ZeroizeOnDrop))]
pub struct NotWide([u8; 32]); // $ Alert

// Derives under the negation of one that it lacks.
#[cfg_attr(not(feature = "absent"), derive(Zeroize, ZeroizeOnDrop))]
pub struct NotAbsent([u8; 32]);

// Derives under all of a set of options, one of which the crate lacks.
#[cfg_attr(all(feature = "absent", target_pointer_width = "64"), derive(Zeroize, ZeroizeOnDrop))]
pub struct AllAbsent([u8; 32]); // $ Alert

// Derives under all of a set of options, which it has.
#[cfg_attr(all(target_pointer_width = "64", not(feature = "absent")), derive(Zeroize, ZeroizeOnDrop))]
pub struct AllWide([u8; 32]);

// Derives under any of a set of options, none of which it has.
#[cfg_attr(any(feature = "absent", target_pointer_width = "16"), derive(Zeroize, ZeroizeOnDrop))]
pub struct AnyAbsent([u8; 32]); // $ Alert

// Derives under an option that is always off.
#[cfg_attr(false, derive(Zeroize, ZeroizeOnDrop))]
pub struct Never([u8; 32]); // $ Alert

// Derives under an option that only the crate built for tests has.
#[cfg_attr(test, derive(Zeroize, ZeroizeOnDrop))]
pub struct TestOnly([u8; 32]); // $ Alert
