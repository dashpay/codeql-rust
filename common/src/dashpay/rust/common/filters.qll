/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Common predicates for telling code that does not ship.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.source_lines
import rust
private import codeql.rust.internal.PathResolution

/**
 * Gets what the `cfg` attribute `a` asks for, if a row holds it all.
 *
 * Quoted values and comments go, as a feature may be named for tests.
 */
private string cfgText(Attr a) {
  exists(string relPath, string content |
    a.getMeta() instanceof CfgMeta and
    fileRelPath(fileOf(a), relPath) and
    sourceLineContent(relPath, startLine(a), content) and
    result =
      content
          .regexpReplaceAll("\"[^\"]*\"|/\\*.*?\\*/|\\s", "")
          .regexpCapture(".*?#\\[cfg\\((.*?)\\)\\].*", 1)
  )
}

/** Gets the operands of the `all(..)` that `a` asks for, less nested groups. */
private string operands(Attr a) {
  result = cfgText(a).regexpCapture("all\\((.*)\\)", 1)
  or
  // Each step drops the innermost groups, until none is left.
  result = operands(a).regexpReplaceAll("(all|any|not)\\([^()]*\\)", "")
}

/**
 * Holds if `a` is a `cfg` that only a test build meets, as far as can be told.
 *
 * The extractor drops the text of a `cfg`, so a `sourceLineContent` row decides
 * where there is one. Elsewhere an atom as long as `test` is taken for it,
 * though it may be `unix`. A group may be an `any(..)`, so it proves nothing.
 */
private predicate testCfg(Attr a) {
  cfgText(a) = "test"
  or
  // A `test` in a nested group may be one of several choices, so a list that
  // still has a group in it proves nothing.
  exists(string list | list = operands(a) and not list.matches("%(%") | list.splitAt(",") = "test")
  or
  not exists(cfgText(a)) and
  exists(CfgAtom p | p = a.getMeta().(CfgMeta).getCfgPredicate() |
    p.getLocation().getEndColumn() - p.getLocation().getStartColumn() = 3
  )
}

/** Holds if `m` is named `tests` or `test` and only a test build has it. */
private predicate testModule(Module m) {
  nameOf(m) = ["tests", "test"] and
  testCfg(m.getAnAttr())
}

/** Materialises test module spans per file. */
pragma[nomagic]
private predicate testModuleSpan(File file, int mStart, int mEnd) {
  exists(Module m |
    testModule(m) and
    file = fileOf(m) and
    mStart = startLine(m) and
    mEnd = endLine(m)
  )
}

/** Holds if `t` is written inside a test module. */
private predicate inTestModule(Locatable t) {
  exists(File file, int mStart, int mEnd |
    testModuleSpan(file, mStart, mEnd) and
    file = fileOf(t) and
    startLine(t) > mStart and
    endLine(t) <= mEnd
  )
}

/** Holds if `m` loads `file` as its body. */
private predicate loads(Module m, File file) {
  fileImport(m, any(SourceFile f | f.getFile() = file))
}

/**
 * Holds if `file` is part of what ships: a crate root, or a file that a shipped
 * module loads. One that a test module loads too still ships.
 */
private predicate shippedFile(File file) {
  exists(SourceFile f | f.getFile() = file) and
  not ignoredByRow(file, _) and
  (
    not loads(_, file)
    or
    file = any(Crate c).getSourceFile().getFile()
    or
    exists(Module m | loads(m, file) |
      shippedFile(fileOf(m)) and not testModule(m) and not inTestModule(m)
    )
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
  inTestModule(t)
  or
  exists(File f | f = fileOf(t) and exists(SourceFile s | s.getFile() = f) and not shippedFile(f))
}

/**
 * Holds if `n` sits inside a `debug_assert!`, `debug_assert_eq!` or
 * `debug_assert_ne!`, which a release build compiles out.
 */
predicate inDebugAssertion(AstNode n) {
  n.(MacroCall).resolveMacro().(Addressable).getCanonicalPath() =
    ["core::macros::debug_assert", "core::macros::debug_assert_eq", "core::macros::debug_assert_ne"]
  or
  inDebugAssertion(n.getParentNode())
}
