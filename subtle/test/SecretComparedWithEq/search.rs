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
