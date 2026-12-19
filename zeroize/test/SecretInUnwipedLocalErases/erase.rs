use zeroize::Zeroize;

// A secret by a model row.
pub struct Key(pub [u8; 32]);

fn scrub(buf: &mut [u8; 32]) {
    buf.zeroize();
}

fn scrub_second(_kept: &mut [u8; 32], gone: &mut [u8; 32]) {
    gone.zeroize();
}

fn scrub_copy(mut buf: [u8; 32]) {
    buf.zeroize();
}

// Erased by a helper that erases all it is lent.
pub fn scrubbed(key: &Key) -> u8 {
    let mut copy = key.0;
    let first = copy[0];
    scrub(&mut copy);
    first
}

// Erased by the helper only on some paths.
pub fn sometimes(key: &Key, last: bool) -> u8 {
    let mut copy = key.0; // $ Alert
    let first = copy[0];
    if last {
        scrub(&mut copy);
    }
    first
}

// Lent to a helper that erases its other parameter.
pub fn mismatched(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    let mut spare = [0u8; 32];
    scrub_second(&mut copy, &mut spare);
    copy[0]
}

// Passed by value to a helper, which erases its own copy.
pub fn duplicated(key: &Key) -> u8 {
    let copy = key.0; // $ Alert
    scrub_copy(copy);
    copy[0]
}

// Erased, and then filled again.
pub fn refilled(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    scrub(&mut copy);
    copy = key.0;
    copy[0]
}

fn erase_trailing_newline(_buf: &mut [u8; 32]) {}

// Lent to a helper named for erasing, which erases nothing.
pub fn trimmed(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    erase_trailing_newline(&mut copy);
    copy[0]
}

async fn tick() {}

// Waits before the erase, and may be dropped there.
pub async fn awaited(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    tick().await;
    scrub(&mut copy);
    0
}

// Erased byte by byte.
pub fn walked(key: &Key) -> u8 {
    let mut copy = key.0;
    let first = copy[0];
    for byte in copy.iter_mut() {
        byte.zeroize();
    }
    first
}

// Copied off a mutable view, and the copy is erased.
pub fn collected(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    copy.as_mut_slice().to_vec().zeroize();
    copy[0]
}

// Overwritten with zeroes by one volatile write.
pub fn overwritten(key: &Key) -> u8 {
    let mut copy = key.0;
    let first = copy[0];
    unsafe { core::ptr::write_volatile(&mut copy, [0u8; 32]) };
    first
}

// Overwritten in its first byte alone.
pub fn nicked(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    unsafe { core::ptr::write_volatile(copy.as_mut_ptr(), 0) };
    copy[1]
}

// Erased through the trait, called by its path.
pub fn by_trait(key: &Key) -> u8 {
    let mut copy = key.0;
    let first = copy[0];
    Zeroize::zeroize(&mut copy);
    first
}

fn zeroize_soon(_buf: &mut [u8; 32]) {}

// Lent to a helper named like an erase of `zeroize`, which erases nothing.
pub fn named_only(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    let first = copy[0];
    zeroize_soon(&mut copy);
    first
}
