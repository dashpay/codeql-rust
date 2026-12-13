// Named as in `ecdh`, but that module's row does not reach it.
pub struct SharedSecret([u8; 32]);

impl SharedSecret {
    pub fn to_secret_bytes(self) -> [u8; 32] {
        self.0 // $ Alert
    }
}
