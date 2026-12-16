use super::erase::Key;
use zeroize::Zeroize;

fn scrub(buf: &mut [u8; 32]) {
    buf.zeroize();
}

fn scrub_and_fill(buf: &mut [u8; 32], source: &[u8; 32]) {
    buf.zeroize();
    *buf = *source;
}

// Lent to a helper that fills it again.
pub fn restored(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    let first = copy[0];
    scrub_and_fill(&mut copy, &key.0);
    first
}

// Erased by a step that another build leaves out.
pub fn gated(key: &Key) -> u8 {
    let mut copy = key.0; // $ Alert
    let first = copy[0];
    #[cfg(not(windows))]
    scrub(&mut copy);
    first
}

// Erased by every build that has the function.
#[cfg(not(windows))]
pub fn gated_whole(key: &Key) -> u8 {
    let mut copy = key.0;
    let first = copy[0];
    scrub(&mut copy);
    first
}

// May panic between the copy and the erase.
pub fn panicked(key: &Key, ready: bool) -> u8 {
    let mut copy = key.0; // $ Alert
    if !ready {
        panic!("not ready");
    }
    let first = copy[0];
    scrub(&mut copy);
    first
}
