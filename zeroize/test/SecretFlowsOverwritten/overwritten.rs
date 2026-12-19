// A crate whose only erase is a volatile write over a field.
pub struct Hasher {
    state: [u8; 32],
    tag: [u8; 32],
}

impl Hasher {
    // Overwrites a field of `self`, and returns a copy taken before.
    pub fn finalize(&mut self) -> [u8; 32] {
        let out = self.state;
        unsafe { core::ptr::write_volatile(&mut self.state, [0u8; 32]) };
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn finalize_tag(&mut self) -> [u8; 32] {
        let out = self.tag;
        unsafe { core::ptr::write_volatile(&mut self.state, [0u8; 32]) };
        out
    }
}

