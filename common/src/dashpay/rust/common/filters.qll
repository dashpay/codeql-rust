/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Common predicates for telling code that does not ship.
 */

import dashpay.rust.common.ast
import rust

/** Materialises test module spans per file. */
pragma[nomagic]
private predicate testModuleSpan(File file, int mStart, int mEnd) {
  exists(Module m |
    file = fileOf(m) and
    mStart = startLine(m) and
    mEnd = endLine(m) and
    nameOf(m) = "tests" and
    m.getAnAttr().getMeta() instanceof CfgMeta
  )
}

/** Holds if `t` is inside a test module, test file, or benchmark. */
predicate isTestCode(Locatable t) {
  fileOf(t).getAbsolutePath().matches(["%/tests/%", "%/bench/%"])
  or
  exists(File file, int mStart, int mEnd |
    testModuleSpan(file, mStart, mEnd) and
    file = fileOf(t) and
    startLine(t) > mStart and
    endLine(t) <= mEnd
  )
}
