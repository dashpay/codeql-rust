use super::scalar::Scalar;

impl Scalar {
    // Moves the counter by a digit of the secret, and indexes with it.
    pub fn shifts(&self, out: &mut [u64; 4]) {
        for (mut i, limb) in self.0.iter().enumerate() {
            i = (i + (*limb & 3) as usize) & 3;
            out[i] = *limb; // $ Alert
        }
    }
}

impl Scalar {
    // Pairs each limb with its place, the limb first.
    fn enumerate(&self) -> [(u64, usize); 2] {
        [(self.0[0], 0), (self.0[1], 1)]
    }

    // Takes the first of a pair from a method of its own named `enumerate`.
    pub fn own_counter(&self, out: &mut [u64; 4]) {
        for (i, _) in self.enumerate() {
            out[(i & 3) as usize] = 0; // $ Alert
        }
    }
}
