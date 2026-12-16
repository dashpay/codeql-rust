#![no_implicit_prelude]

use ::core::ops::{Drop, FnMut};
use ::core::ptr;

pub trait Idle: ::core::marker::Sized {
    type Item;
    fn for_each<F: FnMut(Self::Item)>(self, _f: F) {}
}

impl<'a> Idle for ::core::slice::IterMut<'a, u8> {
    type Item = &'a mut u8;
}

// Walks its bytes with a `for_each` of the workspace, which does nothing.
pub struct Idled([u8; 32]); // $ Alert

impl Drop for Idled {
    fn drop(&mut self) {
        self.0.iter_mut().for_each(|b| unsafe { ptr::write_volatile(b, 0u8) });
    }
}
