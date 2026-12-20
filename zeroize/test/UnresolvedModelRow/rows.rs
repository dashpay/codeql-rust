// Model rows naming items here and elsewhere. A row naming no item is
// reported at its parent: this file for a module it loads, the item otherwise.
pub mod nested {
    pub struct Present;
} // $ Alert

// Suppressed by an `ignoreLeak` row, which must not hide a stale row under it.
pub struct Suppressed; // $ Alert

// Waived for a query whose id one row misspells.
pub struct Waived; // $ Alert

// Rows name its parameter and its local, and misspell one of each.
pub fn helper(seed: u8) -> u8 {
    let staged = seed;
    staged
} // $ Alert

// A type where a function belongs, beside a function where one does.
pub struct Tagged; // $ Alert

pub fn tagged() -> u8 {
    1
}

// Functions where a type belongs, and types where a function does.
pub fn as_secret() {} // $ Alert

pub fn as_ignored() {} // $ Alert

pub fn as_constant() {} // $ Alert

pub fn as_erasing() {} // $ Alert

pub fn as_storage() {} // $ Alert

pub struct AsSink; // $ Alert

pub struct AsErase; // $ Alert

// An alias of a dependency type where a function belongs. The type has no
// place in the source, so the first file stands in for it.
pub type AliasKey = zeroize::Zeroizing<[u8; 32]>;

// The right kind for each of those hooks.
pub struct Kinded;

impl Kinded {
    pub fn wipe(&mut self) {}
}

pub struct Present; // $ Alert
