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
