use super::compare::Constant;

// Each type is a secret by a model row.

// Compares limb by limb and stops at the first that differs.
#[derive(PartialEq)]
pub struct Limbs {
    pub low: u64,
    pub high: u64,
} // $ Alert

#[derive(PartialEq)]
pub struct LimbPair((u64, u64)); // $ Alert

// Returns between its limbs.
pub struct LimbsByHand {
    pub low: u64,
    pub high: u64,
} // $ Alert

impl PartialEq for LimbsByHand {
    fn eq(&self, other: &Self) -> bool {
        if self.low != other.low {
            return false;
        }
        self.high == other.high
    }
}

// Compares every limb whatever the first one says.
pub struct LimbsJoined {
    pub low: u64,
    pub high: u64,
}

impl PartialEq for LimbsJoined {
    fn eq(&self, other: &Self) -> bool {
        (self.low == other.low) & (self.high == other.high)
    }
}

// Compares flags beside a field that compares in constant time.
#[derive(PartialEq)]
pub struct Flagged {
    pub version: u8,
    pub network: u32,
    pub key: Constant,
} // $ SPURIOUS: Alert

// Orders by one limb, and by the next only when the first is equal.
#[derive(PartialEq, PartialOrd)]
pub struct OrderedLimbs {
    pub high: u64,
    pub low: u64,
} // $ Alert

#[derive(PartialEq, PartialOrd)]
pub struct OrderedScalar(u64);
