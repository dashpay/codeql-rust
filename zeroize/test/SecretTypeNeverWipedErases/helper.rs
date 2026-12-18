use zeroize::Zeroize;

fn scrub(buf: &mut [u8; 32]) {
    buf.zeroize();
}

fn scrub_twice(buf: &mut [u8; 32]) {
    scrub(buf);
    scrub(&mut *buf);
}

// Lends all it holds to a helper that erases it.
pub struct ViaHelper([u8; 32]);

impl Drop for ViaHelper {
    fn drop(&mut self) {
        scrub(&mut self.0);
    }
}

// The same, through a helper of the helper.
pub struct ViaNested([u8; 32]);

impl Drop for ViaNested {
    fn drop(&mut self) {
        scrub_twice(&mut self.0);
    }
}

// Erases each field that is more than a scalar.
pub struct Both {
    pub a: [u8; 32],
    pub b: [u8; 32],
    pub id: u32,
}

impl Drop for Both {
    fn drop(&mut self) {
        scrub(&mut self.a);
        scrub(&mut self.b);
    }
}

// Erases one of its two secret fields.
pub struct Partial {
    pub a: [u8; 32],
    pub b: [u8; 32],
} // $ Alert

impl Drop for Partial {
    fn drop(&mut self) {
        scrub(&mut self.a);
    }
}

fn scrub_if(buf: &mut [u8; 32]) {
    if let 1 = buf[0] {
        buf.zeroize();
    }
}

fn scrub_after(buf: &mut [u8; 32], ready: Option<u8>) {
    ready.unwrap();
    buf.zeroize();
}

fn scrub_head(buf: &mut [u8; 32]) {
    buf[..4].zeroize();
}

// Its helper erases only for some contents.
pub struct Conditional([u8; 32]); // $ Alert

impl Drop for Conditional {
    fn drop(&mut self) {
        scrub_if(&mut self.0);
    }
}

// Its helper may panic before the erase.
pub struct Panicking([u8; 32]); // $ Alert

impl Drop for Panicking {
    fn drop(&mut self) {
        scrub_after(&mut self.0, None);
    }
}

// Its helper erases the first bytes.
pub struct Head([u8; 32]); // $ Alert

impl Drop for Head {
    fn drop(&mut self) {
        scrub_head(&mut self.0);
    }
}

// Calls the helper only when armed.
pub struct Armed {
    pub key: [u8; 32],
    pub armed: bool,
} // $ Alert

impl Drop for Armed {
    fn drop(&mut self) {
        if self.armed {
            scrub(&mut self.key);
        }
    }
}

// Builds a closure that nothing calls.
pub struct Uncalled([u8; 32]); // $ Alert

impl Drop for Uncalled {
    fn drop(&mut self) {
        let _later = || scrub(&mut self.0);
    }
}

// Lends the helper what it borrows, and leaves its own key.
pub struct Borrowing<'a> {
    pub key: [u8; 32],
    pub scratch: &'a mut [u8; 32],
} // $ Alert

impl Drop for Borrowing<'_> {
    fn drop(&mut self) {
        scrub(&mut self.scratch);
    }
}

pub trait Tidy {
    fn tidy(&mut self);
}

impl Tidy for [u8; 32] {
    fn tidy(&mut self) {}
}

fn tidy_any<T: Tidy>(value: &mut T) {
    value.tidy();
}

// Its helper calls whatever impl it is given.
pub struct Generic([u8; 32]); // $ Alert

impl Drop for Generic {
    fn drop(&mut self) {
        tidy_any(&mut self.0);
    }
}

// Erases its fields in a method of its own.
pub struct ViaMethod {
    pub key: [u8; 32],
    pub id: u32,
}

impl ViaMethod {
    fn wipe(&mut self) {
        scrub(&mut self.key);
    }
}

impl Drop for ViaMethod {
    fn drop(&mut self) {
        self.wipe();
    }
}

fn scrub_bytes(buf: &mut [u8]) {
    buf.zeroize();
}

pub struct Window {
    pub open: [u8; 32],
    pub hidden: [u8; 32],
} // $ Alert

impl core::ops::Deref for Window {
    type Target = [u8];

    fn deref(&self) -> &[u8] {
        &self.open
    }
}

impl core::ops::DerefMut for Window {
    fn deref_mut(&mut self) -> &mut [u8] {
        &mut self.open
    }
}

// Lends the helper what its `deref` leads to, which is half of it.
impl Drop for Window {
    fn drop(&mut self) {
        scrub_bytes(self);
    }
}

pub struct Pool([u8; 32]);

impl Pool {
    fn scrub_other(&mut self, other: &mut [u8; 32]) {
        other.zeroize();
    }
}

// Calls a method by its path, which erases the other argument.
pub struct Mispassed(Pool); // $ Alert

impl Drop for Mispassed {
    fn drop(&mut self) {
        let mut spare = [0u8; 32];
        Pool::scrub_other(&mut self.0, &mut spare);
    }
}

fn scrub_swapped<'a>(mut buf: &'a mut [u8; 32], mut rest: &'a mut [u8; 32]) {
    (buf, rest) = (rest, buf);
    buf.zeroize();
    let _ = rest;
}

// Its helper trades what it was lent before the erase.
pub struct Swapped([u8; 32]); // $ Alert

impl Drop for Swapped {
    fn drop(&mut self) {
        let mut spare = [0u8; 32];
        scrub_swapped(&mut self.0, &mut spare);
    }
}

#[cfg(not(windows))]
fn scrub_here(buf: &mut [u8; 32]) {
    buf.zeroize();
}

#[cfg(windows)]
fn scrub_here(_buf: &mut [u8; 32]) {}

// Lends all to a helper that does nothing in another build.
pub struct Gated([u8; 32]); // $ Alert

impl Drop for Gated {
    fn drop(&mut self) {
        scrub_here(&mut self.0);
    }
}

// Erases through a `Drop` that another build swaps for an empty one.
pub struct Split([u8; 32]); // $ Alert

impl Split {
    fn scrub_all(&mut self) {
        scrub(&mut self.0);
    }
}

#[cfg(not(windows))]
impl Drop for Split {
    fn drop(&mut self) {
        self.scrub_all();
    }
}

#[cfg(windows)]
impl Drop for Split {
    fn drop(&mut self) {}
}

// Erases all it stores. Its marker stores nothing.
pub struct Marked<T> {
    pub key: [u8; 32],
    pub kind: core::marker::PhantomData<T>,
}

impl<T> Drop for Marked<T> {
    fn drop(&mut self) {
        scrub(&mut self.key);
    }
}

// Leaves its only storage, which a marker does not make a flag.
pub struct Limb<T> {
    pub key: u128,
    pub salt: core::marker::PhantomData<T>,
} // $ Alert

impl<T> Drop for Limb<T> {
    fn drop(&mut self) {
        let mut spare = [0u8; 32];
        scrub(&mut spare);
    }
}

struct Scrubber;

impl Scrubber {
    fn run(&self, gone: &mut [u8; 32], _kept: &mut [u8; 32]) {
        gone.zeroize();
    }
}

// Lends what it holds to a method of another type.
pub struct ViaScrubber([u8; 32]);

impl Drop for ViaScrubber {
    fn drop(&mut self) {
        Scrubber.run(&mut self.0, &mut [0u8; 32]);
    }
}

// The same, as the argument that the method leaves alone.
pub struct ViaOther([u8; 32]); // $ Alert

impl Drop for ViaOther {
    fn drop(&mut self) {
        Scrubber.run(&mut [0u8; 32], &mut self.0);
    }
}
