use super::scalar::Scalar;
use std::collections::{BTreeSet, HashSet, VecDeque};

impl Scalar {
    // Searches text made from a limb, stopping at the first match.
    pub fn finds_text(&self) -> bool {
        let b = self.0[0].to_le_bytes();
        let s = core::str::from_utf8(&b).unwrap_or("");
        s.find('x') == Some(0) // $ Alert
    }

    // Searches a deque of the limbs, stopping at the first match.
    pub fn finds_queued(&self) -> bool {
        let d: VecDeque<u64> = self.0.iter().copied().collect();
        d.contains(&7) // $ Alert
    }

    // Looks a limb up in a hash set, in time that depends on it.
    pub fn finds_hashed(&self) -> bool {
        let d: HashSet<u64> = self.0.iter().copied().collect();
        d.contains(&7) // $ Alert
    }

    // Looks a limb up in a tree, stopping where it is found.
    pub fn finds_sorted(&self) -> bool {
        let d: BTreeSet<u64> = self.0.iter().copied().collect();
        d.contains(&7) // $ Alert
    }
}
