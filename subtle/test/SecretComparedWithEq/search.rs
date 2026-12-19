use crate::compare::Key;

impl Key {
    // Looks for its bytes in a list, stopping at the first match.
    pub fn is_listed(&self) -> bool {
        const WEAK: [[u8; 32]; 1] = [[0u8; 32]];
        WEAK.contains(&self.0) // $ Alert
    }

    // Looks for public bytes in a public list.
    pub fn knows(&self, v: &[u8; 32]) -> bool {
        const KNOWN: [[u8; 32]; 1] = [[0u8; 32]];
        KNOWN.contains(v)
    }
}

impl Key {
    // Looks for one of its bytes in a list, stopping at the first match.
    pub fn byte_listed(&self) -> bool {
        const SUPPORTED: [u8; 2] = [1, 2];
        SUPPORTED.contains(&self.0[3]) // $ Alert
    }

    // Looks for a public byte in a public list.
    pub fn knows_byte(&self, v: u8) -> bool {
        const SUPPORTED: [u8; 2] = [1, 2];
        SUPPORTED.contains(&v)
    }

    // Checks that input starts with one of its bytes.
    pub fn leads(&self, provided: &[u8]) -> bool {
        provided.starts_with(&[self.0[0]]) // $ Alert
    }

    // Compares one of its bytes with `==`, which takes constant time.
    pub fn first_is(&self) -> bool {
        self.0[0] == 1
    }
}
