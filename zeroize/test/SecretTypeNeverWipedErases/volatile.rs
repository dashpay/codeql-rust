use core::ptr;

fn zero_bytes(buf: &mut [u8]) {
    for byte in buf.iter_mut() {
        unsafe { ptr::write_volatile(byte, 0) };
    }
}

fn set_bytes(buf: &mut [u8], value: u8) {
    for byte in buf.iter_mut() {
        unsafe { ptr::write_volatile(byte, value) };
    }
}

// Writes a zero over each byte.
pub struct EachByte([u8; 32]);

impl Drop for EachByte {
    fn drop(&mut self) {
        zero_bytes(&mut self.0);
    }
}

// Writes zeroes over its array at once.
pub struct Whole([u8; 32]);

impl Drop for Whole {
    fn drop(&mut self) {
        unsafe { ptr::write_volatile(&mut self.0, [0u8; 32]) };
    }
}

// Writes a zero over its first byte.
pub struct OneByte([u8; 32]); // $ Alert

impl Drop for OneByte {
    fn drop(&mut self) {
        unsafe { ptr::write_volatile(self.0.as_mut_ptr(), 0) };
    }
}

// Writes what is no zero.
pub struct Ones([u8; 32]); // $ Alert

impl Drop for Ones {
    fn drop(&mut self) {
        unsafe { ptr::write_volatile(&mut self.0, [1u8; 32]) };
    }
}

// Clears a register that a pointer field leads to.
pub struct Register {
    pub key: [u8; 32],
    pub status: *mut u32,
} // $ Alert

impl Drop for Register {
    fn drop(&mut self) {
        unsafe { ptr::write_volatile(self.status, 0) };
    }
}

// Erases one of the two scalars it is made of.
pub struct OneLimb {
    pub high: u128,
    pub low: u128,
} // $ Alert

impl Drop for OneLimb {
    fn drop(&mut self) {
        unsafe { ptr::write_volatile(&mut self.high, 0) };
    }
}

// Passes the zero to the helper that writes it.
pub struct Passed([u8; 32]); // $ SPURIOUS: Alert

impl Drop for Passed {
    fn drop(&mut self) {
        set_bytes(&mut self.0, 0);
    }
}

// Walks the items left in each `Vec`, and not those popped before.
pub struct Ragged([Vec<[u8; 32]>; 2]); // $ Alert

impl Drop for Ragged {
    fn drop(&mut self) {
        for row in self.0.iter_mut() {
            for key in row.iter_mut() {
                unsafe { core::ptr::write_volatile(key, [0; 32]) };
            }
        }
    }
}

// Walks the items left in each `Vec`, through a closure.
pub struct Frayed([Vec<[u8; 32]>; 2]); // $ Alert

impl Drop for Frayed {
    fn drop(&mut self) {
        self.0.iter_mut().for_each(|row| {
            row.iter_mut().for_each(|key| unsafe { ptr::write_volatile(key, [0; 32]) })
        });
    }
}
