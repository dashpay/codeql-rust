use super::redact::Redacted;

// Each type is a secret by a model row, or holds one. The rows for its
// attributes are as `contrib/gen_srclines.py` writes them.

// Prints its bytes through a derive that a `cfg_attr` adds.
#[cfg_attr(target_pointer_width = "64", derive(Debug))]
pub struct GatedPrinted([u8; 32]); // $ Alert

// Derives `Debug` that way over a field that redacts, which prints nothing.
#[cfg_attr(target_pointer_width = "64", derive(Debug))]
pub struct GatedForwarding(Redacted);

// The same, under an option that only a build for tests has.
#[cfg_attr(test, derive(Debug))]
pub struct TestForwarding(Redacted); // $ Alert
