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

// Erases a local of its `Drop`, and none of its own.
pub struct ErasesLocal([u8; 32]); // $ Alert

impl Drop for ErasesLocal {
    fn drop(&mut self) {
        let mut spare = self.0;
        spare.zeroize();
    }
}

// Erases its fields, taken out of `self` by a pattern.
pub struct Destructured {
    pub key: [u8; 32],
    pub salt: [u8; 32],
}

impl Drop for Destructured {
    fn drop(&mut self) {
        let Self { key, salt } = self;
        key.zeroize();
        salt.zeroize();
    }
}

// Erases the key of either variant, as a `match` on `self` binds it.
pub enum Variants {
    Short([u8; 16]),
    Long([u8; 32]),
}

impl Drop for Variants {
    fn drop(&mut self) {
        match self {
            Self::Short(key) => key.zeroize(),
            Self::Long(key) => key.zeroize(),
        }
    }
}

// Erases what it takes out of itself.
pub struct Taken(Option<Box<[u8; 32]>>);

impl Drop for Taken {
    fn drop(&mut self) {
        if let Some(mut key) = self.0.take() {
            key.zeroize();
        }
    }
}

// Erases a clone of its key.
pub struct Cloned([u8; 32]); // $ Alert

impl Drop for Cloned {
    fn drop(&mut self) {
        let mut copy = self.0.clone();
        copy.zeroize();
    }
}

// Erases its array through a borrow that a method lends.
pub struct BySlice([u8; 32]);

impl Drop for BySlice {
    fn drop(&mut self) {
        self.0.as_mut_slice().zeroize();
    }
}

// Erases its array through `*self`.
pub struct ByDeref([u8; 32]);

impl Drop for ByDeref {
    fn drop(&mut self) {
        (*self).0.zeroize();
    }
}

// Takes a borrow of its array, then points it at a local before the erase.
pub struct Redirected([u8; 32]); // $ Alert

impl Drop for Redirected {
    fn drop(&mut self) {
        let mut spare = [0u8; 32];
        let mut held = &mut self.0;
        held[0] = 1;
        held = &mut spare;
        held.zeroize();
    }
}

// Copies its array out by a pattern, and erases the copy.
pub struct PatternCopy([u8; 32]); // $ Alert

impl Drop for PatternCopy {
    fn drop(&mut self) {
        let &mut Self(mut copy) = self;
        copy.zeroize();
    }
}

#[derive(Clone, Copy, Zeroize)]
pub struct Pair(pub [u8; 16], pub [u8; 16]);

// Copies a field of a `Copy` type out, and erases the copy.
pub struct PairCopy {
    pub key: Pair,
} // $ Alert

impl Drop for PairCopy {
    fn drop(&mut self) {
        let mut copy = self.key;
        copy.0.zeroize();
    }
}

// Takes its key out of an `Option`, and erases it.
pub struct TakenOut(Option<[u8; 32]>);

impl Drop for TakenOut {
    fn drop(&mut self) {
        if let Some(mut key) = self.0.take() {
            key.zeroize();
        }
    }
}

// Swaps zeroes in for its key, and erases what comes out.
pub struct Replaced([u8; 32]);

impl Drop for Replaced {
    fn drop(&mut self) {
        let mut old = core::mem::replace(&mut self.0, [0u8; 32]);
        old.zeroize();
    }
}
