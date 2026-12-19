/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Checks the model rows of the secret rules against the
 *              database, so that a row that names nothing is reported.
 */

import dashpay.rust.common.files
import dashpay.rust.common.filters
import dashpay.rust.common.fmt
import dashpay.rust.common.paths
import dashpay.rust.common.secret.rules
import rust
private import codeql.rust.internal.PathResolution

/**
 * Gets where `n` is written: a crate's root file, the file a `mod name;`
 * loads, or else the item itself. Sites outside the source go.
 */
private Locatable siteOf(ItemNode n) {
  (
    result = n.(Crate).getSourceFile()
    or
    fileImport(n, result)
    or
    not n instanceof Crate and not fileImport(n, _) and result = n
  ) and
  exists(result.getFile().getRelativePath())
}

/**
 * Holds if a model row names nothing, which `message` says at `site`.
 *
 * A row for a crate this database lacks, or for a dependency item, has no
 * place in the source, so the first file stands in for it.
 */
predicate unresolvedRow(Locatable site, string message) {
  exists(ModelPath p | danglingRow(p) |
    site = siteOf(parentOfPath(p)) and message = fmt("model row `{0}` names no item", p)
  )
  or
  exists(ModelPath p | crateMissing(p) |
    site = firstSource() and message = fmt("model row `{0}` names no crate here", p)
  )
  or
  exists(ScopePath p, string name | strayVariableRow(p, name) |
    site = siteOf(scopeOf(p)) and
    message = fmt("model row `{0}` names no variable `{1}`", p, name)
  )
  or
  exists(ModelPath p, string local | strayLocalRow(p, local) |
    site = siteOf(itemOf(p)) and
    message = fmt("model row `{0}` names no local `{1}`", p, local)
  )
  or
  exists(ModelPath p, string rule | strayRuleRow(p, rule) |
    (if exists(siteOf(itemOf(p))) then site = siteOf(itemOf(p)) else site = firstSource()) and
    message = fmt("model row `{0}` names no query `{1}`", p, rule)
  )
  or
  exists(ModelPath p | strayValueRow(p) |
    (if exists(siteOf(itemOf(p))) then site = siteOf(itemOf(p)) else site = firstSource()) and
    message = fmt("model row `{0}` names no function", p)
  )
  or
  exists(ItemPath p, string kind | wrongKindRow(p, kind) |
    (if exists(siteOf(itemOf(p))) then site = siteOf(itemOf(p)) else site = firstSource()) and
    message = fmt("model row `{0}` names no {1}", p, kind)
  )
}

/** Gets a source file of the workspace. */
private File workspaceSource() {
  isWorkspaceFile(result) and exists(SourceFile s | s.getFile() = result)
}

/** Gets the first source file of the workspace, by path. */
private SourceFile firstSource() {
  result.getFile() = min(File f | f = workspaceSource() | f order by f.getRelativePath())
}

/** Gets the number of source files of the workspace that `pattern` matches. */
private int matched(string pattern) {
  ignorePaths(pattern) and
  result = count(File f | f = workspaceSource() and ignoredByRow(f, pattern))
}

/**
 * Holds if an `ignorePaths` row matches no file or every file, which
 * `message` says at `site`.
 *
 * A row has no place in the source, so the first file stands in for it.
 */
predicate unmatchedPathRow(SourceFile site, string message) {
  site = firstSource() and
  exists(string pattern |
    matched(pattern) = 0 and message = fmt("path row `{0}` matches no file", pattern)
    or
    matched(pattern) = count(workspaceSource()) and
    message = fmt("path row `{0}` matches every file", pattern)
  )
}
