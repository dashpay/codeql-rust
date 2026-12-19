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

/** Holds if `t` carries `#[derive(...name...)]` detected via source-line scanning. */
bindingset[name]
predicate hasDerive(TypeItem t, string name) {
  exists(Attr a, int srcLine, string relPath, string content |
    a = t.getAnAttr() and
    (
      a.getMeta().getMetaPath().getText() = "derive" or
      a.getMeta() instanceof CfgAttrMeta
    ) and
    fileRelPath(fileOf(t), relPath) and
    sourceLineContent(relPath, srcLine, content) and
    content.regexpMatch(".*\\b" + name + "\\b.*") and
    lineWithin(srcLine, a)
  )
}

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
