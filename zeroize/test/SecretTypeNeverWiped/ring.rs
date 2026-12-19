use arrayvec::ArrayVec;
use hybrid_array::{sizes::U4, Array};
use zeroize::{Zeroize, ZeroizeOnDrop, Zeroizing};

// A key that erases itself, which a container of them leaves to it.
#[derive(Zeroize, ZeroizeOnDrop)]
pub struct Sk([u8; 32]);

// A key nothing erases.
pub struct Raw([u8; 32]); // $ Alert

// Containers that deref to a slice of keys that erase themselves.
pub struct RingAv {
    pub keys: ArrayVec<Sk, 4>,
}

pub struct RingHa {
    pub keys: Array<Sk, U4>,
}

pub struct RingVec {
    pub keys: Vec<Sk>,
}

pub struct RingAvZ {
    pub keys: ArrayVec<Zeroizing<[u8; 32]>, 4>,
}

// The same containers of what nothing erases.
pub struct RingAvBytes {
    pub keys: ArrayVec<[u8; 32], 4>,
} // $ Alert

pub struct RingHaRaw {
    pub keys: Array<Raw, U4>,
} // $ Alert

pub struct RingVecRaw {
    pub keys: Vec<Raw>,
} // $ Alert

// Of a parameter, which may be anything.
pub struct RingAny<T> {
    pub keys: ArrayVec<T, 4>,
} // $ Alert

// A wrapper whose field erases itself, which a container of them leaves to it.
pub struct Wrap {
    pub key: Sk,
}

pub struct RingAvWrap {
    pub keys: ArrayVec<Wrap, 4>,
}

pub struct RingVecWrap {
    pub keys: Vec<Wrap>,
}

pub struct RingArrWrap {
    pub keys: [Wrap; 4],
}

// A wrapper of what nothing erases, and one that holds such a field too.
pub struct WrapRaw {
    pub key: Raw,
} // $ Alert

pub struct WrapMixed {
    pub key: Sk,
    pub raw: [u8; 32],
}

pub struct RingAvWrapRaw {
    pub keys: ArrayVec<WrapRaw, 4>,
} // $ Alert

pub struct RingVecWrapRaw {
    pub keys: Vec<WrapRaw>,
} // $ Alert

pub struct RingAvWrapMixed {
    pub keys: ArrayVec<WrapMixed, 4>,
} // $ Alert

// A wrapper one level deeper, and one with a length beside its key.
pub struct WrapNested {
    pub inner: Wrap,
}

pub struct WrapLen {
    pub key: Sk,
    pub len: u32,
}

pub struct RingAvNested {
    pub keys: ArrayVec<WrapNested, 4>,
}

pub struct RingVecLen {
    pub keys: Vec<WrapLen>,
}

// The same over what nothing erases, and over a key kept in a scalar.
pub struct WrapNestedRaw {
    pub inner: WrapRaw,
} // $ Alert

pub struct WrapScalar {
    pub key: u128,
}

pub struct RingAvNestedRaw {
    pub keys: ArrayVec<WrapNestedRaw, 4>,
} // $ Alert

pub struct RingVecScalar {
    pub keys: Vec<WrapScalar>,
} // $ Alert
