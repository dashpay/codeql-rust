// Model rows naming items here and elsewhere. A row naming no item is
// reported at its parent: this file for a module it loads, the item otherwise.
pub mod nested {
    pub struct Present;
} // $ Alert

// Suppressed by an `ignoreLeak` row, which must not hide a stale row under it.
pub struct Suppressed; // $ Alert

pub struct Present; // $ Alert
