use super::redact::Redacted;
use core::fmt;
use core::marker::PhantomData;

// Each type derives `Debug` and is a secret by a model row.

// Carries raw storage.
#[derive(Debug)]
pub struct InOption(Option<[u8; 32]>); // $ Alert

// Borrows raw storage.
#[derive(Debug)]
pub struct Borrowing(&'static [u8; 32]); // $ Alert

// Holds nothing but a scalar.
#[derive(Debug)]
pub struct Scalar(u128); // $ Alert

// Holds nothing but scalars, in limbs and in a carrier.
#[derive(Debug)]
pub struct Limbs {
    pub low: (u64, u64),
    pub high: Option<u64>,
} // $ Alert

// Keeps its bytes in a container of a constant capacity.
#[derive(Debug)]
pub struct Inline(arrayvec::ArrayVec<u8, 32>); // $ Alert

#[derive(Debug)]
pub struct Limb(u64);

// Holds an array of a workspace scalar that prints.
#[derive(Debug)]
pub struct LimbArray([Limb; 4]); // $ Alert

// Holds a secret scalar that prints beside one that redacts.
#[derive(Debug)]
pub struct HoldsScalar {
    pub scalar: Scalar,
    pub key: Redacted,
} // $ Alert

// Holds flags beside a field that redacts.
#[derive(Debug)]
pub struct Flagged<T> {
    pub key: Redacted,
    pub id: u32,
    pub expiry: Option<Limb>,
    pub tag: PhantomData<T>,
}

// Holds redacting fields in a dependency's container, which may print more.
#[derive(Debug)]
pub struct InlineRedacted(arrayvec::ArrayVec<Redacted, 2>); // $ SPURIOUS: Alert

pub struct HiddenLimb(u64);

impl fmt::Debug for HiddenLimb {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("HiddenLimb(..)")
    }
}

// Holds nothing but a scalar, which redacts.
#[derive(Debug)]
pub struct HoldsHidden(HiddenLimb);

pub struct Printing([u8; 32]);

impl fmt::Debug for Printing {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{:?}", self.0)
    }
}

// Holds a field that prints its bytes by hand.
#[derive(Debug)]
pub struct HoldsPrinting(Printing); // $ Alert

// Holds whatever its argument is.
#[derive(Debug)]
pub struct Generic<T>(T); // $ Alert

// Holds a trait object, which may print anything.
#[derive(Debug)]
pub struct Dynamic(Box<dyn fmt::Debug>); // $ Alert

// Holds a string of the standard library that takes no argument.
#[derive(Debug)]
pub struct InCString(std::ffi::CString); // $ Alert

// Holds redacting fields in a container that prints only its elements.
#[derive(Debug)]
pub struct Several(Vec<Redacted>);

pub struct Labelled {
    key: [u8; 32],
    version: u32,
}

impl fmt::Debug for Labelled {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Labelled").field("version", &self.version).finish()
    }
}

// Holds a field that prints only its version by hand.
#[derive(Debug)]
pub struct HoldsLabelled(Labelled);

// Derives `Debug` in a way that the extractor does not expand.
#[cfg_attr(all(), derive(Debug))]
pub struct Unexpanded([u8; 32]);

#[derive(Debug)]
pub struct HoldsUnexpanded(Unexpanded); // $ Alert

pub enum Either {
    Left([u8; 32]),
    Right([u8; 32]),
}

impl fmt::Debug for Either {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Either::Left(bytes) | Either::Right(bytes) => write!(f, "{:?}", bytes),
        }
    }
}

// Holds a field that prints its bytes through a pattern.
#[derive(Debug)]
pub struct HoldsEither(Either); // $ Alert

macro_rules! bytes {
    () => {
        [u8; 32]
    };
}

// Holds a type that a macro writes, which does not resolve.
#[derive(Debug)]
pub struct Expanded(Redacted, Box<bytes!()>); // $ Alert

#[derive(Debug, Clone, Copy)]
pub enum Bit {
    Zero,
    One,
}

// Holds its bits as variants, which their names give away.
#[derive(Debug)]
pub struct Bits([Bit; 256]); // $ Alert

// Holds part of the secret in a scalar, which is taken for a flag.
#[derive(Debug)]
pub struct Shared {
    pub share: u128,
    pub key: Redacted,
} // $ MISSING: Alert

// Redacts itself, and lends its bytes to whoever asks.
pub struct Veiled([u8; 32]);

impl fmt::Debug for Veiled {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str("Veiled")
    }
}

impl Veiled {
    fn expose(&self) -> &[u8; 32] {
        &self.0
    }
}

pub struct Exposing(Veiled);

impl fmt::Debug for Exposing {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_tuple("Exposing").field(self.0.expose()).finish()
    }
}

// Holds a field that prints what its own field would redact.
#[derive(Debug)]
pub struct HoldsExposing(Exposing); // $ Alert

pub struct Reaching(Veiled);

impl fmt::Debug for Reaching {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "{:02x}", self.0.0[0])
    }
}

#[derive(Debug)]
pub struct HoldsReaching(Reaching); // $ Alert

fn dump(f: &mut fmt::Formatter<'_>, key: &Veiled) -> fmt::Result {
    write!(f, "{:02x?}", key.0)
}

pub struct Dumping(Veiled);

impl fmt::Debug for Dumping {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        dump(f, &self.0)
    }
}

#[derive(Debug)]
pub struct HoldsDumping(Dumping); // $ Alert

pub struct Passing(Veiled, u32);

impl fmt::Debug for Passing {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.debug_struct("Passing").field("key", &self.0).field("id", &self.1).finish()
    }
}

// Holds a field that leaves the printing to a field that redacts.
#[derive(Debug)]
pub struct HoldsPassing(Passing);

// Holds a redacting field in a generic wrapper of the workspace.
#[derive(Debug)]
pub struct HoldsGeneric(Generic<Redacted>); // $ SPURIOUS: Alert
