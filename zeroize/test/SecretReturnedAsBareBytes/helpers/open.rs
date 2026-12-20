use zeroize::Zeroizing;

// Returns what it is lent as bare bytes.
pub fn bare(held: &Zeroizing<[u8; 32]>) -> [u8; 32] {
    **held // $ Alert
}

// Returns a copy of what it is lent in `Zeroizing`.
pub fn wrapped(held: &Zeroizing<[u8; 32]>) -> Zeroizing<[u8; 32]> {
    Zeroizing::new(**held)
}
