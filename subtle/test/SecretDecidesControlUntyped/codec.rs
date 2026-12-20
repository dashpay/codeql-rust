// A crate that keeps its secret in a plain slice, with no type to declare.

const Q: u16 = 3329;

fn decode(bytes: &[u8], out: &mut [u16]) {
    for i in 0..out.len() {
        out[i] = u16::from(bytes[2 * i]) | (u16::from(bytes[2 * i + 1]) << 8);
    }
}

// Rejects a key by whether any of its coefficients is out of range.
pub fn encode(ek: &[u8]) -> Result<u16, ()> {
    let mut t = [0u16; 4];
    let t = &mut t[..];
    decode(ek, t);
    if t.iter().any(|&c| c >= Q) { // $ Alert
        return Err(());
    }
    Ok(t[0])
}

// Branches on a parameter a row names for this function alone.
pub fn decapsulate(dk: &[u8]) -> u8 {
    if dk[0] & 1 == 1 { 1 } else { 0 } // $ Alert
}

// A parameter of the same name in another function is public.
pub fn checksum(dk: &[u8]) -> u8 {
    if dk[0] & 1 == 1 { 1 } else { 0 }
}

// A plain word of the workspace, secret here by a row naming the parameter.
pub struct Word(pub u64);

// Branches on a bit of that parameter.
pub fn check(x: Word) -> u8 {
    if x.0 & 1 != 0 { 1 } else { 0 } // $ Alert
}

// Branches on a bit of a word of a list a row names.
pub fn pick(xs: [Word; 2]) -> u8 {
    if xs[0].0 & 1 != 0 { 1 } else { 0 } // $ MISSING: Alert
}

// A pair of words, secret here by a row naming the parameter.
pub struct Pair {
    pub a: Word,
}

// Branches on a bit of a word of a pair a row names.
pub fn pick_field(h: Pair) -> u8 {
    if h.a.0 & 1 != 0 { 1 } else { 0 } // $ MISSING: Alert
}

// Picks a point by an index a row names.
pub fn pick_at(pts: [Point; 2], i: usize) -> u8 {
    if pts[i].0 & 1 != 0 { 1 } else { 0 } // $ Alert
}

fn decode_streamed(bytes: &[u8], out: &mut [u16]) {
    let mut out = out.iter_mut();
    for pair in bytes.chunks_exact(2) {
        if let Some(c) = out.next() {
            *c = u16::from(pair[0]) | (u16::from(pair[1]) << 8);
        }
    }
}

// Rejects as above, through a decoder that writes through an iterator.
pub fn encode_streamed(ek: &[u8]) -> Result<u16, ()> {
    let mut t = [0u16; 4];
    let t = &mut t[..];
    decode_streamed(ek, t);
    if t.iter().any(|&c| c >= Q) { // $ Alert
        return Err(());
    }
    Ok(t[0])
}

// Rejects as above, through a buffer the caller lends.
pub fn encode_into(ek: &[u8], out: &mut [u16]) -> Result<u16, ()> {
    decode_streamed(ek, out);
    if out.iter().any(|&c| c >= Q) { // $ Alert
        return Err(());
    }
    Ok(out[0])
}

// Branches on a local that a row names for this function.
pub fn derive(bytes: &[u8]) -> u8 {
    let seed = bytes[0];
    if seed & 1 == 1 { 1 } else { 0 } // $ Alert
}

// Every function of a module a row names has the secret.
pub mod inner {
    pub fn mix(nonce: u8) -> u8 {
        if nonce & 1 == 1 { 1 } else { 0 } // $ Alert
    }
}

// A function outside that module does not.
pub fn mix(nonce: u8) -> u8 {
    if nonce & 1 == 1 { 1 } else { 0 }
}

// Searches a password, stopping at the first match.
pub fn has_digit(pw: &str) -> bool {
    pw.contains('7') // $ Alert
}

// Branches on a bit of a copy of a parameter a row names.
pub fn check_copy(x: Word) -> u8 {
    let y = x;
    if y.0 & 1 != 0 { 1 } else { 0 } // $ Alert
}

// A point of the workspace, public though made from a secret.
pub struct Point(pub u64);

impl Point {
    fn mul_base(w: &Word) -> Point {
        Point(w.0.wrapping_mul(7))
    }
}

// Branches on a point made from a parameter a row names.
pub fn commit(x: Word) -> u8 {
    let p = Point::mul_base(&x);
    if p.0 & 1 != 0 { 1 } else { 0 }
}

// Draws a word, secret by a row naming the function.
pub fn draw_word() -> Word {
    Word(7)
}

// Branches on a bit of a drawn word.
pub fn drawn() -> u8 {
    let w = draw_word();
    if w.0 & 1 != 0 { 1 } else { 0 } // $ Alert
}

// Branches on a point made from a drawn word.
pub fn drawn_point() -> u8 {
    let p = Point::mul_base(&draw_word());
    if p.0 & 1 != 0 { 1 } else { 0 }
}

// A view the workspace declares and implements nowhere.
pub trait View {
    fn as_slice(&self) -> &[u8];
}

// Branches on the first byte of a view of a parameter a row names.
pub fn viewed<V: View>(v: &V) -> u8 {
    if v.as_slice()[0] == 0 { 1 } else { 0 } // $ Alert
}
