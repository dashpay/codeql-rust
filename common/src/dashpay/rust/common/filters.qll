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

/**
 * Holds if files whose path below the source root, with a leading `/`, matches
 * `pattern` hold no shipped code. CodeQL cannot tell the workspace's layout.
 * Rows live in `defaults.model.yml`.
 */
extensible predicate ignorePaths(string pattern);

/**
 * Gets the path of `f` below the source root, with a leading `/`, or its
 * absolute path for a file outside the root.
 */
private string sourcePath(File f) {
  result = "/" + f.getRelativePath()
  or
  not exists(f.getRelativePath()) and result = f.getAbsolutePath()
}

/** Holds if the `ignorePaths` row `pattern` names `f`. */
predicate ignoredByRow(File f, string pattern) {
  ignorePaths(pattern) and sourcePath(f).matches(pattern)
}

/** Holds if `t` is inside a test module, or in a file no release ships. */
predicate isTestCode(Locatable t) {
  ignoredByRow(fileOf(t), _)
  or
  exists(File file, int mStart, int mEnd |
    testModuleSpan(file, mStart, mEnd) and
    file = fileOf(t) and
    startLine(t) > mStart and
    endLine(t) <= mEnd
  )
}
