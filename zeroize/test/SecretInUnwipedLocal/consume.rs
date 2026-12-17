use super::escape::Key;
use zeroize::Zeroizing;

pub trait Sink: Sized {
    fn seal(self) -> Zeroizing<Vec<u8>>;
    fn finish(self) -> usize;
    fn peek(&self) -> usize;
    fn glance(self: &Self) -> Option<u8>;
    fn expose(self) -> Option<&'static mut [u8]>;
    fn drained(self) -> std::vec::IntoIter<u8>;
}

impl Sink for Vec<u8> {
    fn seal(self) -> Zeroizing<Vec<u8>> {
        Zeroizing::new(self)
    }

    fn finish(self) -> usize {
        self.len()
    }

    fn peek(&self) -> usize {
        self.len()
    }

    fn glance(self: &Self) -> Option<u8> {
        self.first().copied()
    }

    fn expose(self) -> Option<&'static mut [u8]> {
        Some(self.leak())
    }

    fn drained(self) -> std::vec::IntoIter<u8> {
        self.into_iter()
    }
}

// Moved into a method that hands its storage on.
pub fn sealed(key: &Key) -> usize {
    let copy: Vec<u8> = key.0.to_vec();
    copy.seal().len()
}

// Moved into a method that returns a number, and so drops it.
pub fn finished(key: &Key) -> usize {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.finish()
}

// Lent, by `&self` and by a `self` written as a borrow.
pub fn peeked(key: &Key) -> usize {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.peek()
}

pub fn glanced(key: &Key) -> bool {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.glance().is_some()
}

// Leaked, so nothing can erase it.
pub fn leaked(key: &Key) -> usize {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.leak().len()
}

pub fn exposed(key: &Key) -> bool {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.expose().is_some()
}

// Turned into an iterator that drops it, by another name.
pub fn drained(key: &Key) -> u32 {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.drained().map(u32::from).sum()
}

pub trait Measure: Sized {
    fn first_of(self) -> Option<u8>;
    fn measured(self) -> Result<(usize, u8), ()>;
    fn halved(self) -> Option<Vec<u8>>;
}

impl Measure for Vec<u8> {
    fn first_of(self) -> Option<u8> {
        self.first().copied()
    }

    fn measured(self) -> Result<(usize, u8), ()> {
        Ok((self.len(), 0))
    }

    fn halved(mut self) -> Option<Vec<u8>> {
        self.truncate(16);
        Some(self)
    }
}

// Moved into methods that hand back numbers in a wrapper, and so drop it.
pub fn first_of(key: &Key) -> bool {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.first_of().is_some()
}

pub fn measured(key: &Key) -> bool {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.measured().is_ok()
}

// Moved into a method that hands the storage back in a wrapper.
pub fn halved(key: &Key) -> Option<Vec<u8>> {
    let copy: Vec<u8> = key.0.to_vec();
    copy.halved()
}

pub trait Replace: Sized {
    fn fresh(self) -> Vec<u8>;
    fn discarded(self) -> Vec<u8>;
    fn renamed(self) -> Vec<u8>;
}

impl Replace for Vec<u8> {
    fn fresh(self) -> Vec<u8> {
        vec![0; self.len()]
    }

    fn discarded(self) -> Vec<u8> {
        drop(self);
        Vec::new()
    }

    fn renamed(self) -> Vec<u8> {
        let kept = self;
        kept
    }
}

// Moved into methods that drop it, and return storage of their own.
pub fn fresh(key: &Key) -> Vec<u8> {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.fresh()
}

pub fn discarded(key: &Key) -> Vec<u8> {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.discarded()
}

// Moved into a method that gives it a new name, and returns it.
pub fn renamed(key: &Key) -> Vec<u8> {
    let copy: Vec<u8> = key.0.to_vec();
    copy.renamed()
}

pub struct Parts {
    pub key: Vec<u8>,
    pub id: u32,
}

impl Parts {
    pub fn into_key(self) -> Vec<u8> {
        self.key
    }
}

// Moved into a method that returns the field with the storage.
pub fn field_returned(key: &Key) -> Vec<u8> {
    let parts = Parts { key: key.0.to_vec(), id: 1 };
    parts.into_key()
}

// Converted into an array, which copies the bytes out and frees the rest.
pub fn converted(key: &Key) -> Result<[u8; 32], Vec<u8>> {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.try_into()
}

pub trait Shuffle: Sized {
    fn assigned(self) -> Vec<u8>;
    fn listed(self) -> [Vec<u8>; 1];
}

impl Shuffle for Vec<u8> {
    fn assigned(self) -> Vec<u8> {
        let kept;
        kept = self;
        kept
    }

    fn listed(self) -> [Vec<u8>; 1] {
        [self]
    }
}

// Moved into methods that hand it on by an assignment and in an array.
pub fn assigned(key: &Key) -> Vec<u8> {
    let copy: Vec<u8> = key.0.to_vec();
    copy.assigned()
}

pub fn listed(key: &Key) -> [Vec<u8>; 1] {
    let copy: Vec<u8> = key.0.to_vec();
    copy.listed()
}
