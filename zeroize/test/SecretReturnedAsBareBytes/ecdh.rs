// Its accessor is allowed by a row naming its full path.
pub struct SharedSecret([u8; 32]);

impl SharedSecret {
    pub fn to_secret_bytes(self) -> [u8; 32] {
        self.0
    }
}
