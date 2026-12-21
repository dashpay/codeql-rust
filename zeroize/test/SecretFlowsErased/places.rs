use zeroize::{Zeroize, Zeroizing};

pub struct Hasher {
    state: [u8; 32],
    tag: [u8; 32],
}

impl Hasher {
    // Erases a field of `self`, and returns a copy taken before.
    pub fn finalize(&mut self) -> [u8; 32] {
        let out = self.state;
        self.state.zeroize();
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // Erases one field, and returns another that it never erases.
    pub fn finalize_tag(&mut self) -> [u8; 32] {
        let out = self.tag;
        self.state.zeroize();
        out
    }
}

#[derive(Zeroize)]
pub struct Seed([u8; 32]);

impl Seed {
    // Erases `self`, and returns a copy of its bytes.
    pub fn into_bytes(mut self) -> [u8; 32] {
        let out = self.0;
        self.zeroize();
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }
}

pub struct State {
    k: [u8; 32],
    n: u8,
}

// Erases one field of a local, and returns a copy of it.
pub fn field(seed: &[u8; 32]) -> [u8; 32] {
    let mut st = State { k: *seed, n: 1 };
    let out = st.k;
    st.k.zeroize();
    st.n = 0;
    out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
}

// Erases the payload of an `Option` in place, and returns a copy of it.
pub fn payload(seed: &[u8; 32]) -> [u8; 32] {
    let mut held = Some(*seed);
    let out = held.unwrap();
    if let Some(bytes) = held.as_mut() {
        bytes.zeroize();
    }
    out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
}

// Not reachable from outside the crate, and erases its scratch.
fn derive_private(seed: &[u8; 32]) -> [u8; 32] {
    let mut scratch = *seed;
    let out = scratch;
    scratch.zeroize();
    out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
}

pub fn derive_kept(seed: &[u8; 32]) -> Zeroizing<[u8; 32]> {
    Zeroizing::new(derive_private(seed))
}

// Not reachable from outside the crate, and erases nothing itself.
fn widen(buf: &[u8; 32]) -> [u8; 32] {
    *buf
}

pub fn derive_first(seed: &[u8; 32]) -> u8 {
    let mut scratch = *seed;
    let first = widen(&scratch)[0];
    scratch.zeroize();
    first
}

// Copies its scratch out one byte at a time, each a scalar.
pub fn bytewise(seed: &[u8; 32], pad: &[u8; 32]) -> [u8; 32] {
    let mut scratch = *seed;
    let mut out = [0u8; 32];
    for i in 0..32 {
        out[i] = scratch[i] ^ pad[i];
    }
    scratch.zeroize();
    out // $ MISSING: Alert[rust/zeroize/secret-returned-as-bare-bytes]
}

// Builds an array of bytes taken from its scratch, each a scalar.
pub fn picked(seed: &[u8]) -> [u8; 2] {
    let mut scratch = seed.to_vec();
    let out = [scratch[0], scratch[1]];
    scratch.zeroize();
    out // $ MISSING: Alert[rust/zeroize/secret-returned-as-bare-bytes]
}

// Erases a field of `self` with a helper of the workspace.
fn scrub(buf: &mut [u8; 32]) {
    buf.zeroize();
}

impl Hasher {
    // Erases a field of `self` by a volatile write, and returns a copy of it.
    pub fn finalize_volatile(&mut self) -> [u8; 32] {
        let out = self.state;
        unsafe { core::ptr::write_volatile(&mut self.state, [0u8; 32]) };
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn finalize_volatile_tag(&mut self) -> [u8; 32] {
        let out = self.tag;
        unsafe { core::ptr::write_volatile(&mut self.state, [0u8; 32]) };
        out
    }

    // Erases a field of `self` with a helper, and returns a copy of it.
    pub fn finalize_scrubbed(&mut self) -> [u8; 32] {
        let out = self.state;
        scrub(&mut self.state);
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn finalize_scrubbed_tag(&mut self) -> [u8; 32] {
        let out = self.tag;
        scrub(&mut self.state);
        out
    }

    // Erases a field of `self` byte by byte, and returns a copy of it.
    pub fn finalize_looped(&mut self) -> [u8; 32] {
        let out = self.state;
        for b in self.state.iter_mut() {
            unsafe { core::ptr::write_volatile(b, 0) };
        }
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn finalize_looped_tag(&mut self) -> [u8; 32] {
        let out = self.tag;
        for b in self.state.iter_mut() {
            unsafe { core::ptr::write_volatile(b, 0) };
        }
        out
    }

    // Not reachable from outside the crate, and erases a field by hand.
    fn finalize_private(&mut self) -> [u8; 32] {
        let out = self.state;
        unsafe { core::ptr::write_volatile(&mut self.state, [0u8; 32]) };
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    pub fn finalize_kept(&mut self) -> Zeroizing<[u8; 32]> {
        Zeroizing::new(self.finalize_private())
    }
}

pub struct Slot {
    held: Option<[u8; 32]>,
    spare: Option<[u8; 32]>,
}

impl Slot {
    // Erases the payload of a field in place, and returns a copy of it.
    pub fn take(&mut self) -> [u8; 32] {
        let out = self.held.unwrap();
        if let Some(bytes) = self.held.as_mut() {
            bytes.zeroize();
        }
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn take_spare(&mut self) -> [u8; 32] {
        let out = self.spare.unwrap();
        if let Some(bytes) = self.held.as_mut() {
            bytes.zeroize();
        }
        out
    }
}

impl Hasher {
    // Erases a field of `self` through a borrow of it, and returns a copy.
    pub fn finalize_aliased(&mut self) -> [u8; 32] {
        let out = self.state;
        let b = &mut self.state;
        b.zeroize();
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn finalize_aliased_tag(&mut self) -> [u8; 32] {
        let out = self.tag;
        let b = &mut self.state;
        b.zeroize();
        out
    }
}

impl Slot {
    // Erases the payload of a field through a chain that lends it.
    pub fn take_chained(&mut self) -> [u8; 32] {
        let out = self.held.unwrap();
        self.held.as_mut().unwrap().zeroize();
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn take_chained_spare(&mut self) -> [u8; 32] {
        let out = self.spare.unwrap();
        self.held.as_mut().unwrap().zeroize();
        out
    }

    // Erases the payload of a field through a local the chain lends it to.
    pub fn take_lent(&mut self) -> [u8; 32] {
        let out = self.held.unwrap();
        let b = self.held.as_mut().unwrap();
        b.zeroize();
        out // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // Returns a copy of the payload it erases, wrapped in `Some`.
    pub fn take_some(&mut self) -> Option<[u8; 32]> {
        let out = self.held.unwrap();
        self.held.as_mut().unwrap().zeroize();
        Some(out) // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, wrapped in `Ok`.
    pub fn take_ok(&mut self) -> Result<[u8; 32], ()> {
        let out = self.held.unwrap();
        self.held.as_mut().unwrap().zeroize();
        Ok(out) // $ Alert[rust/zeroize/secret-returned-as-bare-bytes]
    }

    // The same, returning another field that it never erases.
    pub fn take_some_spare(&mut self) -> Option<[u8; 32]> {
        let out = self.spare.unwrap();
        self.held.as_mut().unwrap().zeroize();
        Some(out)
    }
}
