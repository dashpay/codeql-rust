/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description The crates the extractor loaded.
 */

import rust

/** Gets the name of a crate the extractor loaded `f` into, such as `dash_pkc`. */
string crateOf(File f) { exists(Crate c | c.getASourceFile().getFile() = f | result = c.getName()) }

/**
 * Holds if the crate `crate` owns arithmetic on secrets, which must decide no
 * branch. Rows live in `defaults.model.yml`.
 */
extensible predicate constantTimeCrates(string crate);

/** Holds if `f` is in a crate that owns arithmetic on secrets. */
predicate isConstantTimeCrate(File f) { constantTimeCrates(crateOf(f)) }
