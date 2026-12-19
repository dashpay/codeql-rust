// A key, secret by a row naming its type.
pub struct Key(pub u64);

impl Key {
    // Branches on a bit of the key it is handed.
    pub fn bit(&self) -> u64 {
        if self.0 & 1 != 0 { 1 } else { 0 } // $ Alert
    }

    // Branches on a key it builds from a public number.
    pub fn odd(n: u64) -> u64 {
        let k = Key(n);
        if k.0 & 1 != 0 { 1 } else { 0 }
    }
}


// Branches on a bit of a key it borrows.
pub fn borrowed(k: &Key) -> u64 {
    if k.0 & 1 != 0 { 1 } else { 0 } // $ Alert
}

// A seed, secret by a `secretTypes` row.
pub struct Seed(pub u64);

// Branches on a bit of a seed it borrows.
pub fn seeded(s: &Seed) -> u64 {
    if s.0 & 1 != 0 { 1 } else { 0 } // $ Alert
}

// Branches on a public number of the same width.
pub fn unseeded(n: &u64) -> u64 {
    if n & 1 != 0 { 1 } else { 0 }
}
