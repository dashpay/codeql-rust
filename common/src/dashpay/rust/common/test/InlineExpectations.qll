/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Provides how `InlineExpectationsTestQuery.ql` names a result's
 *              location.
 */

private import rust
private import codeql.util.test.InlineExpectationsTest as T
private import utils.test.internal.InlineExpectationsTestImpl

/** Names a location by its file's relative path and its span. */
module PostProcessingInput implements T::TestPostProcessing::InputSig<Impl> {
  string getRelativeUrl(Location location) {
    exists(File f, int startline, int startcolumn, int endline, int endcolumn |
      location.hasLocationInfo(_, startline, startcolumn, endline, endcolumn) and
      f = location.getFile()
    |
      result =
        f.getRelativePath() + ":" + startline + ":" + startcolumn + ":" + endline + ":" + endcolumn
    )
  }
}
