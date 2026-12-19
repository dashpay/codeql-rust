use super::scalar::Scalar;

extern "C" {
    fn ext_reduce(x: u64) -> u64;
}

// A trait the workspace declares and implements nowhere.
pub trait FromLimb {
    fn from_limb(x: u64) -> u64;
}

impl Scalar {
    // Compares what a foreign function computes from a limb.
    pub fn reduces_abroad(&self) -> u64 {
        if unsafe { ext_reduce(self.0[0]) } > 2 { 1 } else { 0 } // $ Alert
    }

    // Compares what a trait function with no body computes from a limb.
    pub fn converts_unseen<R: FromLimb>(&self) -> u64 {
        if R::from_limb(self.0[0]) > 2 { 1 } else { 0 } // $ Alert
    }
}
