use super::scalar::Scalar;

impl Scalar {
    // Loops as many times as a digit of the secret says.
    pub fn bounded(&self) -> u64 {
        let mut n = 0;
        for _ in 0..(self.0[0] & 3) { // $ Alert
            n += 1;
        }
        n
    }

    // Cuts a slice where a digit of the secret says.
    pub fn cut(&self, out: &[u64; 4]) -> usize {
        out[..(self.0[0] & 3) as usize].len() // $ Alert
    }
}
