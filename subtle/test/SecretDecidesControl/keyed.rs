// A key, secret by a `secretTypes` row.
pub struct Key(pub u64);

impl Key {
    // Branches on a bit of the key it is handed.
    pub fn bit(&self) -> u64 {
        if self.0 & 1 != 0 { 1 } else { 0 } // $ Alert
    }

    // Branches on a byte of a view that holds none of the key.
    pub fn zeroes(&self) -> u64 {
        if self.to_bytes()[0] == 0 { 1 } else { 0 }
    }

    // Branches on a byte of a view of the key.
    pub fn low_byte(&self) -> u64 {
        if self.as_bytes()[0] == 0 { 1 } else { 0 } // $ Alert
    }

    // Branches on what an operator of its own fixes, whatever the key.
    pub fn inverts(&self) -> u64 {
        if !self > 1 { 1 } else { 0 }
    }

    // Branches on the negated key.
    pub fn negates(&self) -> u64 {
        if -self > 1 { 1 } else { 0 } // $ Alert
    }

    fn to_bytes(&self) -> [u8; 8] {
        [0; 8]
    }

    fn as_bytes(&self) -> [u8; 8] {
        self.0.to_le_bytes()
    }

    // Branches on a key it builds from a public number.
    pub fn odd(n: u64) -> u64 {
        let k = Key(n);
        if k.0 & 1 != 0 { 1 } else { 0 }
    }
}


impl core::ops::Not for &Key {
    type Output = u64;

    // Ignores the key, so returns nothing of it.
    fn not(self) -> u64 {
        0
    }
}

impl core::ops::Neg for &Key {
    type Output = u64;

    // Negates the key.
    fn neg(self) -> u64 {
        self.0.wrapping_neg()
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
