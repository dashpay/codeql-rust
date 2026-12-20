// A trait named like `Debug`, which is not it.
pub trait Debug {
    fn describe(&self) -> &'static str;
}

// Cannot be printed, though it implements a trait named `Debug`.
pub struct Masked([u8; 32]); // $ Alert

impl Debug for Masked {
    fn describe(&self) -> &'static str {
        "Masked(..)"
    }
}

// A marker named like the erasing one, which is not it.
pub trait ZeroizeOnDrop {}

// Declares an erase on drop by the name alone, and is printed.
#[derive(Debug)]
pub struct Session(pub [u8; 32]); // $ Alert

impl ZeroizeOnDrop for Session {}

// Implements a marker of another name, and so holds nothing secret.
pub trait Marker {}

#[derive(Debug)]
pub struct Public(pub [u8; 32]);

impl Marker for Public {}
