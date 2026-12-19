use core::fmt;
use zeroize::{Zeroize, ZeroizeOnDrop};

// A secret scalar whose arithmetic is declared constant time.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Scalar(pub [u64; 4]);

impl fmt::Debug for Scalar {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Scalar(..)")
    }
}

const TABLE: [u64; 16] = [0; 16];

impl Scalar {
    // Branches on a bit of the secret.
    pub fn branches(&self) -> u64 {
        if self.0[0] & 1 == 1 { 1 } else { 0 } // $ Alert
    }

    // Indexes a table with a digit of the secret.
    pub fn looks_up(&self) -> u64 {
        TABLE[(self.0[0] & 15) as usize] // $ Alert
    }

    // Matches on the secret.
    pub fn matches(&self) -> u64 {
        match self.0[1] { // $ Alert
            0 => 1,
            _ => 2,
        }
    }

    // Selects with a mask, deciding nothing.
    pub fn selects(&self, a: u64, b: u64) -> u64 {
        let mask = (self.0[0] & 1).wrapping_neg();
        (a & mask) | (b & !mask)
    }

    // Whether a value is zero is public, as a caller rejects it and retries.
    pub fn rejects(&self) -> u64 {
        if self.0.is_empty() { 0 } else { 1 }
    }

    // Hands the secret to a helper, which runs under the same rule.
    pub fn delegates(&self) -> u64 {
        helper(self.0[2])
    }

    // A debug assertion is compiled out of a release build.
    pub fn checks(&self) -> u64 {
        debug_assert!(self.0[0] < 1 << 62); // $ SPURIOUS: Alert
        self.0[0]
    }

    // Copies by a length, which is public.
    pub fn copies(&self, out: &mut [u64; 4]) {
        let limbs = &self.0[..];
        out[..limbs.len()].copy_from_slice(limbs);
    }

    // Reduces with `%`, which most CPUs run in variable time.
    pub fn reduces(&self) -> u64 {
        self.0[0] % 3329 // $ MISSING: Alert
    }

    // Divides by a constant through a multiply and a shift.
    pub fn divides_by_shift(&self) -> u64 {
        ((self.0[0] as u128 * 0x4ec4_ec4f) >> 40) as u64
    }

    // Stops at the first limb that passes.
    pub fn any_large(&self) -> bool {
        self.0.iter().any(|l| *l > 7) // $ MISSING: Alert
    }

    // Checks limbs a helper wrote into a lent buffer, stopping early.
    pub fn checks_unpacked(&self) -> bool {
        let mut buf = [0u64; 4];
        let out = &mut buf[..];
        unpack(&self.0, out);
        out.iter().any(|l| *l > 9) // $ MISSING: Alert
    }

    // Skips its right side depending on the secret.
    pub fn both(&self) -> bool {
        self.0[0] > 1 && self.0[1] > 1 // $ MISSING: Alert
    }

    // Indexes by the counter `enumerate` pairs with each limb.
    pub fn counts(&self, out: &mut [u64; 4]) {
        for (i, limb) in self.0.iter().enumerate() {
            out[i] = *limb; // $ SPURIOUS: Alert
        }
    }

    // Multiplies through an overloaded operator, which runs under the rule.
    pub fn squares(&self) -> Limb {
        Limb(self.0[0]) * Limb(self.0[1])
    }
}

// A limb whose product is reached only through `*`. Declaring `Zeroize` marks
// it secret, so wrapping a secret in it does not declassify.
#[derive(Zeroize)]
pub struct Limb(pub u64);

impl fmt::Debug for Limb {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Limb(..)")
    }
}

impl core::ops::Mul for Limb {
    type Output = Limb;

    fn mul(self, rhs: Limb) -> Limb {
        if self.0 == 0 { Limb(0) } else { Limb(self.0.wrapping_mul(rhs.0)) } // $ Alert
    }
}

// Copies limbs into a lent buffer. Its loop runs over the length, which is
// public.
fn unpack(src: &[u64; 4], out: &mut [u64]) {
    for i in 0..out.len() {
        out[i] = src[i];
    }
}

// Not declared, but called from a constant-time method.
fn helper(limb: u64) -> u64 {
    if limb > 7 { 1 } else { 0 } // $ Alert
}

// Neither declared nor called from a constant-time function.
pub fn outside(s: &Scalar) -> u64 {
    if s.0[3] == 0 { 1 } else { 0 }
}

trait IsZero {
    fn is_zero(&self) -> bool;
}

impl IsZero for u64 {
    fn is_zero(&self) -> bool {
        *self == 0
    }
}

impl Scalar {
    // Picks an arm by a guard on the secret.
    pub fn guards(&self) -> u64 {
        match () {
            () if self.0[0] == 0 => 1, // $ Alert
            _ => 0,
        }
    }

    // Asks whether a limb is zero, which tells part of the secret.
    pub fn zero(&self) -> u64 {
        if self.0[1].is_zero() { 1 } else { 0 } // $ Alert
    }
}

// A nonce, secret by a row naming the function that draws it.
pub fn draw_nonce() -> u64 {
    7
}

// Branches on a drawn nonce.
pub fn uses_nonce() -> u64 {
    let k = draw_nonce();
    if k & 1 == 1 { 1 } else { 0 } // $ Alert
}

// A secret tag compared by hand, which returns at the first mismatch. The
// equality rule reports the type, so this one leaves its `eq` alone.
pub struct Tag(pub [u8; 16]);

impl PartialEq for Tag {
    fn eq(&self, other: &Self) -> bool {
        for i in 0..16 {
            if self.0[i] != other.0[i] {
                return false;
            }
        }
        true
    }
}

// Erases on request only, so the equality rule leaves it out, and a named
// secret its `eq` branches on is this rule's to report.
#[derive(Zeroize)]
pub struct Limbs(pub [u64; 2]);

impl PartialEq for Limbs {
    fn eq(&self, other: &Self) -> bool {
        let diff_limb = self.0[0] ^ other.0[0];
        if diff_limb != 0 { // $ Alert
            return false;
        }
        self.0[1] == other.0[1]
    }
}
