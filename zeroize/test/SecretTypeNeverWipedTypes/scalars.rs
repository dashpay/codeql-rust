use zeroize::{Zeroize, ZeroizeOnDrop, Zeroizing};

// Keeps a scalar in `Zeroizing`.
pub struct WrappedScalar(Zeroizing<u128>);

#[derive(Zeroize, ZeroizeOnDrop)]
pub struct ErasingScalar(u128);

// Keeps a scalar in a type that erases itself.
pub struct HoldsErasingScalar(ErasingScalar);

// Keeps a second scalar beside one that erases itself.
pub struct MixedScalars {
    pub high: Zeroizing<u64>,
    pub low: u64,
} // $ Alert

// Keeps scalars in maps, whose hasher is no part of what they hold.
pub struct MappedScalars(std::collections::HashMap<u64, u64>); // $ Alert
pub struct ScalarSet(std::collections::HashSet<u64>); // $ Alert
