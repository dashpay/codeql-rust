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
