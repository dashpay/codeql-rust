use super::scalar::Scalar;

impl Scalar {
    // Reads its buffer before a helper writes the secret into it.
    pub fn reads_first(&self) -> bool {
        let mut buf = [0u64; 4];
        if buf[0] != 0 {
            return false;
        }
        copy_limbs(&self.0, &mut buf);
        buf.iter().any(|l| *l > 9) // $ Alert
    }

    // Reads its buffer before the secret is copied in, and again after.
    pub fn copies_late(&self) -> bool {
        let mut buf = [0u64; 4];
        let early = buf.iter().any(|l| *l > 9);
        buf.copy_from_slice(&self.0);
        early || buf.iter().any(|l| *l > 9) // $ Alert
    }

    // The same in a loop, with a new buffer each time round.
    pub fn reads_first_looping(&self) -> bool {
        let mut seen = false;
        for _ in 0..2 {
            let mut buf = [0u64; 4];
            if buf[0] != 0 {
                return false;
            }
            copy_limbs(&self.0, &mut buf);
            seen |= buf.iter().any(|l| *l > 9); // $ Alert
        }
        seen
    }

    // Keeps its buffer across the loop, so the next read sees the secret.
    pub fn reads_last(&self) -> bool {
        let mut buf = [0u64; 4];
        for _ in 0..2 {
            if buf[0] != 0 { // $ Alert
                return false;
            }
            copy_limbs(&self.0, &mut buf);
        }
        true
    }

    // Clears its buffer after a helper writes the secret into it, then reads.
    pub fn clears(&self, out: &mut [u64; 4]) -> bool {
        let mut buf = [0u64; 4];
        copy_limbs(&self.0, &mut buf);
        *out = buf;
        buf = [0; 4];
        buf.iter().any(|l| *l > 9)
    }

    // Clears its buffer after the secret is copied in, then reads.
    pub fn clears_copy(&self, out: &mut [u64; 4]) -> bool {
        let mut buf = [0u64; 4];
        buf.copy_from_slice(&self.0);
        *out = buf;
        buf = [0; 4];
        buf.iter().any(|l| *l > 9)
    }

    // Clears its buffer before the secret is copied in, then reads.
    pub fn clears_first(&self) -> bool {
        let mut buf = [1u64; 4];
        if buf[0] != 1 {
            return false;
        }
        buf = [0; 4];
        buf.copy_from_slice(&self.0);
        buf.iter().any(|l| *l > 9) // $ Alert
    }

    // Clears its buffer at the top of each pass, before it reads it.
    pub fn clears_looping(&self) -> bool {
        let mut buf = [0u64; 4];
        for _ in 0..2 {
            buf = [0; 4];
            if buf[0] != 0 {
                return false;
            }
            copy_limbs(&self.0, &mut buf);
        }
        true
    }
}

fn copy_limbs(src: &[u64; 4], out: &mut [u64; 4]) {
    *out = *src;
}
