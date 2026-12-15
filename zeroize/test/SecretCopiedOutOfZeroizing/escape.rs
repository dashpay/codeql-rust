use zeroize::Zeroizing;

// A secret by a model row, which the flow cases read from.
pub struct Key(pub [u8; 32]);

fn consume(bytes: [u8; 32]) -> u8 {
    bytes[0]
}

// Copies out of `Zeroizing` by value into a callee that erases nothing.
pub fn copied_out(key: &Key) -> u8 {
    let held = Zeroizing::new(key.0);
    consume(*held) // $ Alert
}

// Lends what `Zeroizing` holds.
pub fn lent(key: &Key) -> u8 {
    let held = Zeroizing::new(key.0);
    held[0]
}
