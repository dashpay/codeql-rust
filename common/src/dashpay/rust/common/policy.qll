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

/**
 * Gets the text of the `cfg_attr` `a` from its row, less comments, quoted
 * strings and space.
 */
private string cfgAttrText(Attr a) {
  exists(string relPath, string content |
    a.getMeta() instanceof CfgAttrMeta and
    fileRelPath(fileOf(a), relPath) and
    sourceLineContent(relPath, startLine(a), content) and
    result = content.regexpReplaceAll("\"[^\"]*\"|/\\*.*?\\*/|//.*|\\s", "")
  )
}

/**
 * Gets the last segment of a trait that the `cfg_attr` `a` derives.
 *
 * The extractor does not expand it, so its row is read, and only in a
 * `derive(..)` that the attribute has.
 */
private string cfgAttrDerive(Attr a) {
  pathName(a.getMeta().(CfgAttrMeta).getAMeta().(TokenTreeMeta).getPath()) = "derive" and
  result =
    cfgAttrText(a)
        .regexpFind("(?<=\\bderive\\()[^()]*", _, _)
        .splitAt(",")
        .regexpReplaceAll(".*::", "") and
  result != ""
}

/** Holds if a `cfg_attr` of `t` derives a trait named `name`. */
predicate hasDerive(TypeItem t, string name) { name = cfgAttrDerive(t.getAnAttr()) }

/**
 * Holds if `t` implements the trait at the canonical path `trait`, through an
 * impl the extractor saw or a derive read from source.
 */
bindingset[trait]
predicate hasTrait(TypeItem t, string trait) {
  implementsTrait(t, trait) or hasDerive(t, trait.regexpCapture("(.*::)?(\\w+)", 2))
}

/**
 * Holds if the type at `path` holds secret material. CodeQL cannot tell which
 * types do. Rows live in `defaults.model.yml`.
 */
extensible predicate secretTypes(string path);

/** A type path a `secretTypes` row names. */
private class SecretTypePath extends ModelPath {
  SecretTypePath() { secretTypes(this) }
}

/** Holds if `t` holds secret material, as a `secretTypes` row says. */
predicate isSecretType(TypeItem t) { t = itemOf(any(SecretTypePath p)) }
