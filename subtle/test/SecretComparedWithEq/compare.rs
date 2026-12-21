use subtle::ConstantTimeEq;

// A secret by a model row. Its derived `PartialEq` is for another rule.
#[derive(PartialEq)]
pub struct Key(pub [u8; 32]);

// Its derived `eq` compares bytes with `==`, which is for another rule.
#[derive(PartialEq, Eq)]
pub struct Derived(pub [u8; 32]);

impl Key {
    // Compares bytes with `==`, which is `memcmp`.
    pub fn matches(&self, other: &[u8; 32]) -> bool {
        self.0 == *other // $ Alert
    }

    // Compares through `subtle`, and with `==` beside it.
    pub fn matches_both(&self, other: &[u8; 32]) -> bool {
        bool::from(self.0.ct_eq(other)) & (self.0 == *other) // $ Alert
    }

    // Stops at the first non-zero byte.
    pub fn is_null(&self) -> bool {
        self.0.iter().all(|b| *b == 0) // $ Alert
    }

    // Compares through `subtle`, and with `all` beside it.
    pub fn is_weak(&self, other: &[u8; 32]) -> bool {
        bool::from(self.0.ct_eq(other)) | self.0.iter().all(|b| *b == 0) // $ Alert
    }

    // Searches the bytes for a marker, stopping at the first.
    pub fn marks(&self) -> Option<usize> {
        self.0.iter().position(|b| *b == 0xff) // $ Alert
    }

    // Decides through `subtle`.
    pub fn is_null_ct(&self) -> bool {
        self.0.ct_eq(&[0u8; 32]).into()
    }

    // Searches a public table for a public version.
    pub fn accepts(&self, v: u8) -> bool {
        SUPPORTED.contains(&v)
    }

    // A length is public.
    pub fn is_long(&self) -> bool {
        self.0.len() > 16
    }
}

const SUPPORTED: [u8; 2] = [1, 2];

// Compares a buffer it erases by hand, which marks it secret, with `==`.
pub fn erased_matches(seed: &[u8; 32], other: &[u8; 32]) -> bool {
    let mut scratch = *seed;
    let same = scratch == *other; // $ Alert
    unsafe { core::ptr::write_volatile(&mut scratch, [0u8; 32]) };
    same
}

// Compares a buffer it does not erase, which nothing marks secret.
pub fn copied_matches(seed: &[u8; 32], other: &[u8; 32]) -> bool {
    let copy = *seed;
    copy == *other
}
