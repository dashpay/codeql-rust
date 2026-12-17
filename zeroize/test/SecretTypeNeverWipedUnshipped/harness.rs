// Fuzz targets, benches and examples ship with no release, and rows name
// their paths, so the rules leave them be.
#[path = "fuzz/fuzz_targets/input.rs"]
mod fuzz_input;
#[path = "benches/support/key.rs"]
mod bench;
#[path = "examples/support/key.rs"]
mod demo;

// A module named `build`, which ships, unlike a build script.
mod build;

// Directories that only a row can tell from shipped code.
#[path = "suite/tests/key.rs"]
mod unlisted_tests;
#[path = "suite/bench/key.rs"]
mod unlisted_bench;

// The body of a test module declared out of line.
#[cfg(test)]
#[path = "unit/keys.rs"]
mod tests;

// A file that ships, and that a test module loads as well.
#[path = "unit/shared.rs"]
mod shared;
#[cfg(test)]
#[path = "unit/shared.rs"]
mod test;
