// The root of another crate, which no module but a test one loads.
#[cfg(test)]
#[path = "tests/root.rs"]
mod tests;
