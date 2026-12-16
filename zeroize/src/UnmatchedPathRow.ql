/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/unmatched-path-row
 * @name Path row matches no file or every file
 * @description An `ignorePaths` row must match some of the workspace's files,
 *              not none or all.
 * @kind problem
 * @precision high
 * @problem.severity warning
 * @tags maintainability
 */

import dashpay.rust.common.files
import dashpay.rust.common.filters
import dashpay.rust.common.fmt
import rust

/** Gets a source file of the workspace. */
File workspaceSource() { isWorkspaceFile(result) and exists(SourceFile s | s.getFile() = result) }

/** Gets the number of source files of the workspace that `pattern` matches. */
int matched(string pattern) {
  ignorePaths(pattern) and
  result = count(File f | f = workspaceSource() and ignoredByRow(f, pattern))
}

// A row has no place in the source, so the first file stands in for it.
from SourceFile e, string message
where
  e.getFile() = min(File f | f = workspaceSource() | f order by f.getRelativePath()) and
  exists(string pattern |
    matched(pattern) = 0 and message = fmt("path row `{0}` matches no file", pattern)
    or
    matched(pattern) = count(workspaceSource()) and
    message = fmt("path row `{0}` matches every file", pattern)
  )
select e, message
