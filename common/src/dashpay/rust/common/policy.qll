/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Rule-specific policy predicates for type classification.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.crates
import dashpay.rust.common.filters
import dashpay.rust.common.paths
import dashpay.rust.common.source_lines
import dashpay.rust.common.traits
import rust

/** Gets a pattern for a string or a character literal. */
private string literal() {
  result = "\"(?:\\\\.|[^\"\\\\])*\"|b?r(?<h>#*)\".*?\"\\k<h>|'(?:\\\\.|[^'\\\\])'"
}

/** Gets the row of the `cfg_attr` `a`, less comments and space. */
private string cfgAttrText(Attr a) {
  exists(string relPath, string content |
    a.getMeta() instanceof CfgAttrMeta and
    fileRelPath(fileOf(a), relPath) and
    sourceLineContent(relPath, startLine(a), content) and
    result = content.regexpReplaceAll("(" + literal() + ")|/\\*.*?\\*/|//.*|\\s", "$1")
  )
}

/** Gets the row of `a` with each literal dropped, but for a plain word. */
private string cfgAttrCode(Attr a) {
  result = cfgAttrText(a).regexpReplaceAll("(\"[\\w.+-]*\")|" + literal(), "$1")
}

/** Gets how many groups are open in the code of `a` before `i`. */
private int cfgDepth(Attr a, int i) {
  exists(cfgAttrCode(a)) and i = 0 and result = 0
  or
  exists(string c, int d | c = cfgAttrCode(a).charAt(i - 1) and d = cfgDepth(a, i - 1) |
    if c = "("
    then result = d + 1
    else
      if c = ")"
      then result = d - 1
      else result = d
  )
}

/** Holds if the code of `a` has `c`, one of `(`, `)` and `,`, at `i`. */
private predicate cfgMark(Attr a, int i, string c) {
  c = cfgAttrCode(a).charAt(i) and c = ["(", ")", ","]
}

/** Gets the group in the code of `a` that holds the mark at `i`. */
private int cfgParent(Attr a, int i) {
  cfgMark(a, i, _) and
  result = max(int k | cfgMark(a, k, "(") and k < i and cfgDepth(a, k + 1) = cfgDepth(a, i))
}

/** Gets the word before the group at `q` in the code of `a`. */
private string cfgHead(Attr a, int q) {
  exists(string w, int p |
    w = cfgAttrCode(a).regexpFind("\\w+\\(", _, p) and
    q = p + w.length() - 1 and
    result = w.prefix(w.length() - 1)
  )
}

/** Gets where an argument of the group at `q` of `a` ends, or `q` itself. */
private int cfgCut(Attr a, int q) {
  cfgMark(a, q, "(") and result = q
  or
  cfgMark(a, result, [",", ")"]) and cfgParent(a, result) = q
}

/** Holds if argument `i` of the group at `q` of `a` runs from `s` up to `e`. */
private predicate cfgArg(Attr a, int q, int i, int s, int e) {
  s = rank[i + 1](int k | k = cfgCut(a, q) | k) + 1 and
  e = rank[i + 2](int k | k = cfgCut(a, q) | k) and
  e > s
}

/** Holds if the argument from `s` to `e` of `a` is `head(..)`, open at `q`. */
private predicate cfgCall(Attr a, int s, int e, int q, string head) {
  cfgArg(a, _, _, s, e) and
  head = cfgHead(a, q) and
  q = s + head.length() and
  cfgMark(a, e - 1, ")") and
  cfgParent(a, e - 1) = q
}

/**
 * Holds if every crate that holds `a` has the lone option from `s` up to `e`,
 * when `on` is true, or none does, when it is false. A build for tests or for
 * release may differ from the crate on `test` and `debug_assertions`.
 */
private predicate cfgLone(Attr a, int s, int e, boolean on) {
  exists(string c, File f |
    cfgArg(a, _, _, s, e) and
    c = cfgAttrCode(a).substring(s, e) and
    c.regexpMatch("\\w+(=\"[^\"]*\")?") and
    f = fileOf(a) and
    exists(Crate k | k.getASourceFile().getFile() = f)
  |
    on = true and
    not c = ["test", "debug_assertions"] and
    forall(Crate k | k.getASourceFile().getFile() = f | cfgOption(k) = c)
    or
    on = false and
    not exists(Crate k | k.getASourceFile().getFile() = f | cfgOption(k) = c)
  )
}

/** Gets an option of the crate `k`, less space. */
private string cfgOption(Crate k) { result = k.getACfgOption().regexpReplaceAll("\\s", "") }

/** Holds if the condition from `s` to `e` of `a` holds in all its crates. */
private predicate cfgOn(Attr a, int s, int e) {
  cfgLone(a, s, e, true)
  or
  exists(int q | cfgCall(a, s, e, q, "all") and cfgAllFrom(a, q, 0, true))
  or
  exists(int q, int s2, int e2 | cfgCall(a, s, e, q, "any") and cfgArg(a, q, _, s2, e2) |
    cfgOn(a, s2, e2)
  )
  or
  exists(int q, int s2, int e2 | cfgCall(a, s, e, q, "not") and cfgArg(a, q, 0, s2, e2) |
    not cfgArg(a, q, 1, _, _) and cfgOff(a, s2, e2)
  )
}

/** Holds if the condition from `s` to `e` of `a` fails in all its crates. */
private predicate cfgOff(Attr a, int s, int e) {
  cfgLone(a, s, e, false)
  or
  exists(int q, int s2, int e2 | cfgCall(a, s, e, q, "all") and cfgArg(a, q, _, s2, e2) |
    cfgOff(a, s2, e2)
  )
  or
  exists(int q | cfgCall(a, s, e, q, "any") and cfgAllFrom(a, q, 0, false))
  or
  exists(int q, int s2, int e2 | cfgCall(a, s, e, q, "not") and cfgArg(a, q, 0, s2, e2) |
    not cfgArg(a, q, 1, _, _) and cfgOn(a, s2, e2)
  )
}

/**
 * Holds if each argument of the `all` or `any` at `q` of `a`, from the `i`th
 * on, is on, when `on` is true, or off, when it is false.
 */
private predicate cfgAllFrom(Attr a, int q, int i, boolean on) {
  cfgCall(a, _, _, q, ["all", "any"]) and
  i = count(int j | cfgArg(a, q, j, _, _)) and
  on = [true, false]
  or
  exists(int s, int e | cfgAllFrom(a, q, i + 1, on) and cfgArg(a, q, i, s, e) |
    on = true and cfgOn(a, s, e)
    or
    on = false and cfgOff(a, s, e)
  )
}

/** Holds if the `cfg_attr` at `q` of `a`, and each around it, are on. */
private predicate cfgGroupOn(Attr a, int q) {
  exists(int s, int e | cfgHead(a, q) = "cfg_attr" and cfgArg(a, q, 0, s, e) |
    cfgOn(a, s, e) and
    (cfgDepth(a, q) = 0 or cfgGroupOn(a, cfgParent(a, q)))
  )
}

/** Holds if the `cfg_attr` at `q` of `a`, or one around it, is off. */
private predicate cfgGroupOff(Attr a, int q) {
  cfgHead(a, q) = "cfg_attr" and
  (
    exists(int s, int e | cfgArg(a, q, 0, s, e) and cfgOff(a, s, e))
    or
    cfgGroupOff(a, cfgParent(a, q))
  )
}

/** Holds if `m` is a `cfg_attr` that has a `derive`, maybe in a nested one. */
private predicate cfgAttrHasDerive(CfgAttrMeta m) {
  pathName(m.getAMeta().(TokenTreeMeta).getPath()) = "derive"
  or
  cfgAttrHasDerive(m.getAMeta())
}

/**
 * Gets the last segment of a trait that a `derive` of the `cfg_attr` `a`
 * names, directly in its `cfg_attr` group at `q`.
 */
private string cfgAttrDeriveIn(Attr a, int q) {
  cfgAttrHasDerive(a.getMeta()) and
  exists(int d, int s, int e |
    cfgHead(a, d) = "derive" and
    q = cfgParent(a, d) and
    cfgHead(a, q) = "cfg_attr" and
    cfgArg(a, d, _, s, e) and
    result = cfgAttrCode(a).substring(s, e).regexpReplaceAll(".*::", "")
  )
}

/**
 * Holds if a `cfg_attr` of `t` derives a trait named `name`, under options
 * that every crate holding it has.
 */
predicate surelyDerives(TypeItem t, string name) {
  exists(Attr a, int q | a = t.getAnAttr() | name = cfgAttrDeriveIn(a, q) and cfgGroupOn(a, q))
}

/**
 * Gets the last segment of a trait that the `cfg_attr` `a` derives.
 *
 * The extractor does not expand it, so its row is read, and only in a
 * `derive(..)` that the attribute has. One the crate turns off derives nothing.
 */
private string cfgAttrDerive(Attr a) {
  exists(int q | result = cfgAttrDeriveIn(a, q) and not cfgGroupOff(a, q))
}

/** Holds if a `cfg_attr` of `t` derives a trait named `name`. */
private predicate hasDerive(TypeItem t, string name) { name = cfgAttrDerive(t.getAnAttr()) }

/** Gets the last segment of the path `path`, such as `Debug`. */
bindingset[path]
private string lastSegment(string path) { result = path.regexpCapture("(.*::)?(\\w+)", 2) }

/**
 * Holds if `t` implements the trait at the canonical path `trait`, through an
 * impl the extractor saw or a derive read from source.
 */
bindingset[trait]
predicate hasTrait(TypeItem t, string trait) {
  implementsTrait(t, trait) or hasDerive(t, lastSegment(trait))
}

/**
 * Holds if `t` implements the trait at the canonical path `trait`, through an
 * impl the extractor saw or a derive under options that are on.
 */
bindingset[trait]
predicate surelyHasTrait(TypeItem t, string trait) {
  implementsTrait(t, trait) or surelyDerives(t, lastSegment(trait))
}

/**
 * Holds if `t` derives the trait at the canonical path `trait`, through a
 * derive the extractor expanded or one read from source.
 */
bindingset[trait]
predicate derivesTrait(TypeItem t, string trait) {
  hasDerivedImpl(t, trait)
  or
  not implementsTrait(t, trait) and hasDerive(t, lastSegment(trait))
}

/**
 * Holds if the type at `path` holds secret material. CodeQL cannot tell which
 * types do. Rows live in `defaults.model.yml`.
 */
extensible private predicate secretTypes(string path);

/** A type path a `secretTypes` row names. */
private class SecretTypePath extends TypePath {
  SecretTypePath() { secretTypes(this) }
}

/** Holds if `t` holds secret material, as a `secretTypes` row says. */
predicate isSecretType(TypeItem t) { t = itemOf(any(SecretTypePath p)) }
