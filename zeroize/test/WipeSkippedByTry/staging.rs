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

fn scrub(buf: &mut [u8; 32]) {
    buf.zeroize();
}

// The `?` leaves before a helper erases the copy.
pub fn skips_helper(seed: &[u8; 32], ok: bool) -> Result<u8, ()> {
    let mut buf = *seed;
    check(ok)?; // $ Alert
    let first = buf[0];
    scrub(&mut buf);
    Ok(first)
}

// Erases when the first check fails, which says nothing of the second.
pub fn erases_one_failure(seed: &[u8; 32], ok: bool) -> Result<u8, ()> {
    let mut buf = *seed;
    let first = buf[0];
    check(ok).map_err(|e| {
        buf.zeroize();
        e
    })?; // $ SPURIOUS: Alert
    check(ok)?; // $ Alert
    buf.zeroize();
    Ok(first)
}

// The `?` leaves before a loop erases the copy.
pub fn skips_loop(seed: &[u8; 32], ok: bool) -> Result<u8, ()> {
    let mut buf = *seed;
    check(ok)?; // $ Alert
    let first = buf[0];
    for byte in buf.iter_mut() {
        byte.zeroize();
    }
    Ok(first)
}
