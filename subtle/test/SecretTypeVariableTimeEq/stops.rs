use core::cmp::Ordering;

// Each type compares by hand and is a secret by a model row.

// Walks both as far as the first pair that differs.
pub struct Zipped([u8; 32]); // $ Alert

impl PartialEq for Zipped {
    fn eq(&self, other: &Self) -> bool {
        self.0.iter().zip(other.0.iter()).all(|(a, b)| a == b)
    }
}

pub struct Prefixed([u8; 32]); // $ Alert

impl PartialEq for Prefixed {
    fn eq(&self, other: &Self) -> bool {
        self.0.starts_with(&other.0)
    }
}

pub struct Iterated(Vec<u8>); // $ Alert

impl PartialEq for Iterated {
    fn eq(&self, other: &Self) -> bool {
        self.0.iter().eq(other.0.iter())
    }
}

// Returns from a loop at the first byte that differs.
pub struct Looping([u8; 32]); // $ Alert

impl PartialEq for Looping {
    fn eq(&self, other: &Self) -> bool {
        for i in 0..32 {
            if self.0[i] != other.0[i] {
                return false;
            }
        }
        true
    }
}

fn first_difference(a: &[u8; 32], b: &[u8; 32]) -> Ordering {
    for (x, y) in a.iter().zip(b) {
        match x.cmp(y) {
            Ordering::Equal => continue,
            unequal => return unequal,
        }
    }
    Ordering::Equal
}

// Leaves the loop to a helper.
pub struct Helped([u8; 32]); // $ Alert

impl PartialEq for Helped {
    fn eq(&self, other: &Self) -> bool {
        first_difference(&self.0, &other.0) == Ordering::Equal
    }
}

// Counts with a condition that no secret decides, in a shape not known.
pub struct Counting([u8; 32]); // $ SPURIOUS: Alert

impl PartialEq for Counting {
    fn eq(&self, other: &Self) -> bool {
        let mut acc = 0u8;
        let mut i = 0;
        loop {
            if i == 32 {
                break;
            }
            acc |= self.0[i] ^ other.0[i];
            i += 1;
        }
        acc == 0
    }
}
