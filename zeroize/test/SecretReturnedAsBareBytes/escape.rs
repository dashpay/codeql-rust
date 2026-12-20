use zeroize::Zeroizing;

// A secret by a model row, which the flow cases read from.
pub struct Key(pub [u8; 32]);

// Returns the key as bare bytes nobody erases.
pub fn to_bytes(key: &Key) -> [u8; 32] {
    key.0 // $ Alert
}

// Same shape as `to_bytes`, ignored until fixed by a row.
pub fn ignored(key: &Key) -> [u8; 32] {
    key.0
}

// Same shape, ignored by a row for this rule.
pub fn ignored_here(key: &Key) -> [u8; 32] {
    key.0
}

// Same shape, ignored by a row for another rule only.
pub fn ignored_elsewhere(key: &Key) -> [u8; 32] {
    key.0 // $ Alert
}

// An `Option` carries its payload out as bare as a plain return.
pub fn maybe_bytes(key: &Key) -> Option<[u8; 32]> {
    Some(key.0) // $ Alert
}

// Returns the key in `Zeroizing`.
pub fn to_wrapped(key: &Key) -> Zeroizing<[u8; 32]> {
    Zeroizing::new(key.0)
}

// Not reachable from outside the crate, so its caller answers for the copy.
fn private_bytes(key: &Key) -> [u8; 32] {
    key.0
}

pub fn use_private(key: &Key) -> u8 {
    private_bytes(key)[0]
}

// A parameter named `tweak` is declared secret, so returning it bare leaks it.
pub fn tweaked(tweak: &[u8; 32]) -> [u8; 32] {
    *tweak // $ Alert
}

// Returns bare bytes that hold no secret.
pub fn filled(seed: u8) -> [u8; 32] {
    [seed; 32]
}

pub type Seed = [u8; 32];

// Returns the key as bare bytes behind an alias.
pub fn to_seed(key: &Key) -> Seed {
    key.0 // $ Alert
}

pub type Fallible<T> = Result<T, ()>;

// Returns the key as bare bytes through an alias that takes the payload.
pub fn try_bytes(key: &Key) -> Fallible<[u8; 32]> {
    Ok(key.0) // $ Alert
}

// The same, through an alias of the standard library.
pub fn io_bytes(key: &Key) -> std::io::Result<[u8; 32]> {
    Ok(key.0) // $ Alert
}

// Returns a copy of the key in a tuple.
pub fn with_tag(key: &Key) -> ([u8; 32], u8) {
    let copy = key.0;
    (copy, 1) // $ Alert
}

pub fn try_with_tag(key: &Key) -> Result<([u8; 32], u8), ()> {
    Ok((key.0, 1)) // $ Alert
}

// Returns the key in `Zeroizing`, beside public bytes.
pub fn wrapped_with_salt(key: &Key) -> (Zeroizing<[u8; 32]>, [u8; 4]) {
    (Zeroizing::new(key.0), [0; 4])
}

// Returns public bytes in an inner tuple, beside the wrapped key.
pub fn nested(key: &Key) -> ((u8, [u8; 4]), Zeroizing<[u8; 32]>) {
    ((1, [0; 4]), Zeroizing::new(key.0))
}

// Returns a copy of the key in a tuple, two wrappers down.
pub fn twice_wrapped(key: &Key) -> Option<Result<([u8; 32], u8), ()>> {
    Some(Ok((key.0, 1))) // $ Alert
}

// An array carries its items out as bare as a plain return.
pub fn both_halves(key: &Key) -> [[u8; 32]; 2] {
    [key.0, key.0] // $ Alert
}

// Returns each copy in `Zeroizing`.
pub fn both_wrapped(key: &Key) -> [Zeroizing<[u8; 32]>; 2] {
    [Zeroizing::new(key.0), Zeroizing::new(key.0)]
}

// Returns the key that a pattern takes apart.
pub fn taken_apart(key: &Key) -> [u8; 32] {
    let Key(bytes) = key;
    *bytes // $ Alert
}

// The same, in a `match` arm.
pub fn matched(key: &Key) -> [u8; 32] {
    match key {
        Key(bytes) => *bytes,
    } // $ Alert
}

// Returns what a pattern takes apart in `Zeroizing`.
pub fn taken_wrapped(key: &Key) -> Zeroizing<[u8; 32]> {
    let Key(bytes) = key;
    Zeroizing::new(*bytes)
}
