/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Reads what the `subtle` crate does to a function or a type.
 *              This covers constant-time comparison.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.traits
import rust
private import codeql.rust.internal.PathResolution

/** Holds if `p` names `CtOption::new`, which carries an optional value. */
predicate ctOptionNew(Path p) {
  resolvePath(p).(Function).getCanonicalPath() = "<subtle::CtOption>::new"
}
