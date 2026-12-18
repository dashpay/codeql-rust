use zeroize::Zeroize;

fn scrub(buf: &mut [u8; 32]) {
    buf.zeroize();
}

fn scrub_and_fill(buf: &mut [u8; 32], source: &[u8; 32]) {
    buf.zeroize();
    *buf = *source;
}

// Its helper fills what it erased.
pub struct Refilled([u8; 32]); // $ Alert

impl Drop for Refilled {
    fn drop(&mut self) {
        let saved = self.0;
        scrub_and_fill(&mut self.0, &saved);
    }
}

// Puts back what it erased.
pub struct Restored([u8; 32]); // $ Alert

impl Drop for Restored {
    fn drop(&mut self) {
        let saved = self.0;
        scrub(&mut self.0);
        self.0 = saved;
    }
}

// The same, after a method of its own has erased it.
pub struct Undone([u8; 32]); // $ Alert

impl Undone {
    fn scrub_all(&mut self) {
        scrub(&mut self.0);
    }
}

impl Drop for Undone {
    fn drop(&mut self) {
        self.scrub_all();
        self.0 = [1; 32];
    }
}

// Erases one field after the other, and one of them twice.
pub struct Twice {
    pub a: [u8; 32],
    pub b: [u8; 32],
}

impl Drop for Twice {
    fn drop(&mut self) {
        scrub(&mut self.a);
        scrub(&mut self.b);
        scrub(&mut self.a);
    }
}

// Its erase is left out of another build.
pub struct Gapped([u8; 32]); // $ Alert

impl Drop for Gapped {
    fn drop(&mut self) {
        #[cfg_attr(windows, cfg(any()))]
        scrub(&mut self.0);
    }
}
