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
