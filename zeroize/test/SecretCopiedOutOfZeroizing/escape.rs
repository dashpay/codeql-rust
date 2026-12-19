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

// A dependency type is `Copy` by its derive, with no row to say so.
pub fn summed(key: &Key) -> crypto_bigint::U256 {
    let held = Zeroizing::new(crypto_bigint::U256::from_le_slice(&key.0));
    *held + *held // $ Alert
}

// Borrows what `Zeroizing` holds, which copies nothing.
pub fn summed_in_place(key: &Key) -> crypto_bigint::U256 {
    let held = Zeroizing::new(crypto_bigint::U256::from_le_slice(&key.0));
    (&*held).wrapping_add(&*held)
}
