use super::escape::Key;
use zeroize::Zeroize;

// Copies the buffer out before the key is lent into it. The erase marks the
// buffer secret from where it is declared.
pub fn before_lending(key: &Key, public: &[u8; 32]) -> [u8; 32] {
    let mut buf = [0u8; 32];
    buf.copy_from_slice(public);
    let out = buf;
    buf.copy_from_slice(&key.0);
    buf.zeroize();
    out // $ SPURIOUS: Alert
}

// Copies the buffer out before the key is lent into it, and erases nothing.
pub fn before_lending_kept(key: &Key, public: &[u8; 32]) -> [u8; 32] {
    let mut buf = [0u8; 32];
    buf.copy_from_slice(public);
    let out = buf;
    buf.copy_from_slice(&key.0);
    out
}

// Copies the buffer out after the key is lent into it.
pub fn after_lending(key: &Key) -> [u8; 32] {
    let mut buf = [0u8; 32];
    buf.copy_from_slice(&key.0);
    let out = buf;
    buf.zeroize();
    out // $ Alert
}

pub struct Part;

// Lends the buffer to a call inside a closure, which runs before the copy.
pub fn lent_in_closure(key: &Key, parts: &[Part]) -> [u8; 32] {
    let mut buf = [0u8; 32];
    parts.iter().for_each(|_| buf.copy_from_slice(&key.0));
    let out = buf;
    out // $ Alert
}

// The same, through a closure held in a local.
pub fn lent_in_local_closure(key: &Key) -> [u8; 32] {
    let mut buf = [0u8; 32];
    let mut fill = || buf.copy_from_slice(&key.0);
    fill();
    let out = buf;
    out // $ Alert
}
