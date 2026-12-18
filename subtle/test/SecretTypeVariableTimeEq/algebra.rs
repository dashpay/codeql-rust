use zeroize::Zeroize;

// Offers only `Zeroize`, a container for public and secret values alike.
#[derive(PartialEq, Zeroize)]
pub struct Poly([u16; 256]);
