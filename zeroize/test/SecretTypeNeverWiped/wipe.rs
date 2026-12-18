use zeroize::{Zeroize, ZeroizeOnDrop, Zeroizing};

// A declared secret with nothing erasing it.
pub struct Bare([u8; 32]); // $ Alert

// Erases itself through a derive.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Derived([u8; 32]);

// Erases itself in a hand-written `Drop`.
pub struct Dropped([u8; 32]);

impl Drop for Dropped {
    fn drop(&mut self) {
        self.0.zeroize();
    }
}

// A `Drop` that erases nothing proves nothing.
pub struct HollowDrop([u8; 32]); // $ Alert

impl Drop for HollowDrop {
    fn drop(&mut self) {}
}

// Its storage sits in `Zeroizing`, which erases it.
pub struct Wrapped(Zeroizing<[u8; 32]>);

// Holds a target that erases nothing, inside a carrier that erases nothing.
pub struct HoldsBare(Option<Bare>); // $ Alert

// Holds it one level further down.
pub struct Outer {
    pub middle: HoldsBare,
} // $ Alert

// Holds a padded key in a dependency's array, erased by nothing.
pub struct PaddedKey {
    pub opad_key: hybrid_array::Array<u8, hybrid_array::sizes::U64>,
} // $ Alert

// Erases itself in `Drop` through a method a row names as an erase.
pub struct Erased([u8; 32]);

impl Erased {
    fn non_secure_erase(&mut self) {
        self.0 = [0u8; 32];
    }
}

impl Drop for Erased {
    fn drop(&mut self) {
        self.non_secure_erase();
    }
}

// Not a target and holds none.
pub struct Public([u8; 32]);

// The same, through a method that no row names.
pub struct Unnamed([u8; 32]); // $ Alert

impl Unnamed {
    fn non_secure_erase(&mut self) {
        self.0 = [0u8; 32];
    }
}

impl Drop for Unnamed {
    fn drop(&mut self) {
        self.non_secure_erase();
    }
}

// Calls the method that a row names by its path.
pub struct ByPath([u8; 32]);

impl ByPath {
    fn non_secure_erase(&mut self) {
        self.0 = [0u8; 32];
    }
}

impl Drop for ByPath {
    fn drop(&mut self) {
        Self::non_secure_erase(self);
    }
}

// Erases itself through the trait, called by its path.
#[derive(Zeroize)]
pub struct ByTrait([u8; 32]);

impl Drop for ByTrait {
    fn drop(&mut self) {
        <Self as Zeroize>::zeroize(self);
    }
}

// Erases its field through the trait, called by its path.
pub struct ByTraitPath([u8; 32]);

impl Drop for ByTraitPath {
    fn drop(&mut self) {
        Zeroize::zeroize(&mut self.0);
    }
}

// Calls a method that is named like an erase, and erases nothing.
pub struct NamedOnly([u8; 32]); // $ Alert

impl NamedOnly {
    fn zeroize_later(&mut self) {}
}

impl Drop for NamedOnly {
    fn drop(&mut self) {
        self.zeroize_later();
    }
}
