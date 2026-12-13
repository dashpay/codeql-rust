use zeroize::Zeroize;

fn check(ok: bool) -> Result<(), ()> {
    if ok { Ok(()) } else { Err(()) }
}

// The `?` leaves before the erase, so the copy stays behind on failure.
pub fn skips(seed: &[u8; 32], ok: bool) -> Result<u8, ()> {
    let mut buf = *seed;
    check(ok)?; // $ Alert
    let first = buf[0];
    buf.zeroize();
    Ok(first)
}

// Erases before the `?`.
pub fn erases_first(seed: &[u8; 32], ok: bool) -> Result<u8, ()> {
    let mut buf = *seed;
    let first = buf[0];
    buf.zeroize();
    check(ok)?;
    Ok(first)
}
