use zeroize::Zeroize;

fn scrub_each(parts: &mut [[u8; 32]; 3]) {
    for part in parts.iter_mut() {
        part.zeroize();
    }
}

fn scrub_until(parts: &mut [[u8; 32]; 3], stop: u8) {
    for part in parts.iter_mut() {
        if part[0] == stop {
            break;
        }
        part.zeroize();
    }
}

fn scrub_first(parts: &mut [[u8; 32]; 3]) {
    for part in parts.iter_mut().take(1) {
        part.zeroize();
    }
}

fn scrub_copies(parts: &mut [[u8; 32]; 3]) {
    for &mut mut part in parts.iter_mut() {
        part.zeroize();
    }
}

fn scrub_rounds(parts: &mut [[u8; 32]; 3], rounds: usize) {
    for _ in 0..rounds {
        parts.zeroize();
    }
}

fn scrub_second(kept: &mut [[u8; 32]; 3], gone: &mut [[u8; 32]; 3]) {
    for (_k, g) in kept.iter_mut().zip(gone.iter_mut()) {
        g.zeroize();
    }
}

// Its helper erases every part.
pub struct InLoop([[u8; 32]; 3]);

impl Drop for InLoop {
    fn drop(&mut self) {
        scrub_each(&mut self.0);
    }
}

// Erases every part inside a closure.
pub struct InClosure([[u8; 32]; 3]);

impl Drop for InClosure {
    fn drop(&mut self) {
        self.0.iter_mut().for_each(|part| part.zeroize());
    }
}

// Its helper may leave the loop early.
pub struct Broken([[u8; 32]; 3]); // $ Alert

impl Drop for Broken {
    fn drop(&mut self) {
        scrub_until(&mut self.0, 0);
    }
}

// Its helper erases the first part.
pub struct First([[u8; 32]; 3]); // $ Alert

impl Drop for First {
    fn drop(&mut self) {
        scrub_first(&mut self.0);
    }
}

// Its helper erases copies that the pattern takes.
pub struct Copies([[u8; 32]; 3]); // $ Alert

impl Drop for Copies {
    fn drop(&mut self) {
        scrub_copies(&mut self.0);
    }
}

// Its helper may loop no times.
pub struct Rounds([[u8; 32]; 3]); // $ Alert

impl Drop for Rounds {
    fn drop(&mut self) {
        scrub_rounds(&mut self.0, 0);
    }
}

// Its helper erases what it walks beside.
pub struct Zipped([[u8; 32]; 3]); // $ Alert

impl Drop for Zipped {
    fn drop(&mut self) {
        let mut spare = [[0u8; 32]; 3];
        scrub_second(&mut self.0, &mut spare);
    }
}

// Builds an iterator that nothing runs.
pub struct Lazy([[u8; 32]; 3]); // $ Alert

impl Drop for Lazy {
    fn drop(&mut self) {
        let _ = self.0.iter_mut().map(|part| part.zeroize());
    }
}

fn scrub_parts(parts: &mut [[u8; 32]]) {
    for part in parts.iter_mut() {
        part.zeroize();
    }
}

// Lends the helper only the parts that are left.
pub struct Shortened(Vec<[u8; 32]>); // $ Alert

impl Drop for Shortened {
    fn drop(&mut self) {
        self.0.pop();
        scrub_parts(&mut self.0);
    }
}

pub struct Half {
    pub walked: [u8; 32],
    pub kept: [u8; 32],
} // $ Alert

impl<'a> IntoIterator for &'a mut Half {
    type Item = &'a mut u8;
    type IntoIter = core::slice::IterMut<'a, u8>;

    fn into_iter(self) -> Self::IntoIter {
        self.walked.iter_mut()
    }
}

fn scrub_half(half: &mut Half) {
    for byte in &mut *half {
        byte.zeroize();
    }
}

// Walks an iterator of its own, which covers half of it.
impl Drop for Half {
    fn drop(&mut self) {
        scrub_half(self);
    }
}

// Erases each item of each row, which are arrays.
pub struct Grid([[[u8; 32]; 2]; 2]);

impl Drop for Grid {
    fn drop(&mut self) {
        for row in self.0.iter_mut() {
            for key in row.iter_mut() {
                key.zeroize();
            }
        }
    }
}
