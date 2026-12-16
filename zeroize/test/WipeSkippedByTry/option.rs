use zeroize::Zeroize;

fn check(ok: bool) -> Result<(), ()> {
    if ok { Ok(()) } else { Err(()) }
}

// The `?` leaves before the payload of an `Option` is erased.
pub fn skips_option(seed: &[u8; 32], ok: bool) -> Result<bool, ()> {
    let mut held = Some(*seed);
    check(ok)?; // $ Alert
    let some = held.is_some();
    held.zeroize();
    Ok(some)
}

// The same, where a pattern erases the payload in place.
pub fn skips_payload(seed: &[u8; 32], ok: bool) -> Result<bool, ()> {
    let mut held = Some(*seed);
    check(ok)?; // $ Alert
    if let Some(bytes) = held.as_mut() {
        bytes.zeroize();
    }
    Ok(held.is_some())
}
