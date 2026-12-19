use arrayvec::ArrayVec;
use hybrid_array::{sizes::U64, Array};
use zeroize::{Zeroize, Zeroizing};

// A secret by a model row, which the flow cases read from.
pub struct Key(pub [u8; 32]);

// The local `staged` is audited by a row. The local `other` is not.
pub fn partly_audited(key: &Key) -> u8 {
    let staged = key.0;
    let other = key.0; // $ Alert
    staged[0] ^ other[0]
}

// Copies the key into a local and erases it.
pub fn erased(key: &Key) -> u8 {
    let mut copy = key.0;
    let first = copy[0];
    copy.zeroize();
    first
}

// Copies the key into `Zeroizing`.
pub fn wrapped(key: &Key) -> u8 {
    let copy = Zeroizing::new(key.0);
    copy[0]
}

// A consuming iterator drops the copy without erasing it.
pub fn summed(key: &Key) -> u32 {
    let copy: Vec<u8> = key.0.to_vec(); // $ Alert
    copy.into_iter().map(u32::from).sum()
}

#[cfg(test)]
mod test {
    use super::*;

    // Test code, whatever its module is named.
    pub fn leaks(key: &Key) -> u8 {
        let copy = key.0;
        copy[0]
    }
}

// A dependency type declared secret, held in a local that never erases.
pub fn kept() -> usize {
    let mut buf: ArrayVec<u8, 32> = ArrayVec::new(); // $ Alert
    buf.push(1);
    buf.len()
}

// Returned, so the caller holds it.
pub fn handed_back() -> ArrayVec<u8, 32> {
    let mut buf: ArrayVec<u8, 32> = ArrayVec::new();
    buf.push(1);
    buf
}

// A local named `key` is declared secret by a row, whatever fills it.
pub fn kept_named(seed: u8) -> u8 {
    let key = [seed; 32]; // $ Alert
    key[0]
}

// A parameter that a row names for this function fills a local.
pub fn kept_nonce(nonce: &[u8; 32]) -> u8 {
    let held = *nonce; // $ Alert
    held[0]
}

// The same name in another function is public.
pub fn kept_other(nonce: &[u8; 32]) -> u8 {
    let held = *nonce;
    held[0]
}

fn prf(prk: &[u8; 32], prev: Option<&[u8; 32]>, counter: u8) -> [u8; 32] {
    let mut out = *prk;
    if let Some(p) = prev {
        out[0] ^= p[0];
    }
    out[1] ^= counter;
    out
}

// The shape of HKDF-Expand. Each block, and the last kept for chaining, stays
// behind.
pub fn expand(prk: &[u8; 32], okm: &mut [u8]) {
    let mut prev: Option<[u8; 32]> = None; // $ Alert
    for (i, chunk) in okm.chunks_mut(32).enumerate() {
        let block = prf(prk, prev.as_ref(), i as u8); // $ Alert
        chunk.copy_from_slice(&block[..chunk.len()]);
        prev = Some(block);
    }
}

fn hash(seed: &[u8; 32]) -> [u8; 64] {
    let mut out = [0u8; 64];
    out[..32].copy_from_slice(seed);
    out
}

fn split(wide: [u8; 64]) -> ([u8; 32], [u8; 32]) {
    let mut a = [0u8; 32];
    let mut b = [0u8; 32];
    a.copy_from_slice(&wide[..32]);
    b.copy_from_slice(&wide[32..]);
    (a, b)
}

// The shape of an ML-KEM key generation. The public seed `rho` is returned.
// The noise seed and the hash it came from stay behind.
pub fn keygen(d: &[u8; 32]) -> [u8; 32] {
    let wide = hash(d); // $ Alert
    let (rho, sigma) = split(wide); // $ Alert
    let mut noise = [0u8; 32]; // $ Alert
    noise.copy_from_slice(&sigma);
    rho
}

type Block = Array<u8, U64>;

// Pads a key to a block. It returns the block, so the caller answers for it.
fn padded(key: &[u8]) -> Block {
    let mut block = Block::default();
    block[..key.len()].copy_from_slice(key);
    block
}

fn absorb(_block: &Block) {}

// The shape of an HMAC key schedule. The masked key block stays behind.
pub fn schedule(key: &[u8]) {
    let mut buf = padded(key); // $ Alert
    buf.iter_mut().for_each(|b| *b ^= 0x36);
    absorb(&buf);
}

fn try_split(wide: [u8; 64]) -> Result<([u8; 32], [u8; 32]), ()> {
    let mut a = [0u8; 32];
    let mut b = [0u8; 32];
    a.copy_from_slice(&wide[..32]);
    b.copy_from_slice(&wide[32..]);
    Ok((a, b))
}

pub fn halves(key: &Key) -> Result<([u8; 32], [u8; 32]), ()> {
    try_split(hash(&key.0))
}

// Hands the local back in an `Option` that a tuple holds.
pub fn maybe_tagged(key: &Key) -> (Option<[u8; 32]>, u8) {
    let copy = key.0;
    (Some(copy), 1)
}

// A dependency cipher declared secret, which erases itself on drop.
pub fn ciphered(key: &Key) -> usize {
    let cipher: aes::Aes128 = aes::cipher::KeyInit::new_from_slice(&key.0[..16]).unwrap();
    core::mem::size_of_val(&cipher)
}

// A dependency key declared secret, whose derive erases it on drop.
pub fn signing(key: &Key) -> usize {
    let sk: blst::min_pk::SecretKey = blst::min_pk::SecretKey::key_gen(&key.0, &[]).unwrap();
    core::mem::size_of_val(&sk)
}

// A dependency array declared secret, which erases on drop only what does.
pub fn arrayed(key: &Key) -> u8 {
    let mut held: Array<u8, U64> = Array::default(); // $ Alert
    held[0] = key.0[0];
    held[0]
}
