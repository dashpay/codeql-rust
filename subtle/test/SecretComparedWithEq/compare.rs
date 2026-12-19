use subtle::ConstantTimeEq;

// A secret by a model row. Its derived `PartialEq` is for another rule.
#[derive(PartialEq)]
pub struct Key(pub [u8; 32]);

impl Key {
    // Compares bytes with `==`, which is `memcmp`.
    pub fn matches(&self, other: &[u8; 32]) -> bool {
        self.0 == *other // $ Alert
    }

    // Compares through `subtle`, and with `==` beside it.
    pub fn matches_both(&self, other: &[u8; 32]) -> bool {
        bool::from(self.0.ct_eq(other)) & (self.0 == *other) // $ Alert
    }

    // Compares one byte at a time, which is no `memcmp`.
    pub fn is_null(&self) -> bool {
        self.0.iter().all(|b| *b == 0)
    }
}
