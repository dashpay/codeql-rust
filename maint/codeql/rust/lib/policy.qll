/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Rule-specific policy predicates for type classification.
 */

import lib.ast
import lib.crates
import lib.filters
import lib.source_lines
import lib.traits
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
 * Holds if `t` implements `name`, through an impl the extractor saw or a
 * derive read from source.
 */
bindingset[name]
predicate hasTrait(TypeItem t, string name) { implementsTrait(t, name) or hasDerive(t, name) }

/** Holds if `t` is a non-wire type (Unencodable derive, or has __CodecMarker w/o Hashable). */
predicate isNotEncodable(TypeItem t) {
  hasDerive(t, "Unencodable")
  or
  implementsTrait(t, "__CodecMarker") and
  not implementsTrait(t, "Hashable")
}

/** Holds if `t` holds secret or security-sensitive material. */
predicate isSecretType(TypeItem t) {
  (
    nameOf(t).regexpMatch(".*(Secret|Private|Seed|Password|Mnemonic|SkBytes|DkBytes|DecapKey).*")
    or
    // A secret share (BlsSkShare) or shared secret (BlsShared), not "Shared" qualifying a word
    // (SharedState). Public shares are excluded below.
    nameOf(t).regexpMatch(".*Share.*") and
    not nameOf(t).regexpMatch(".*Shared.+")
    or
    // Scalar field wrapper holding secret key material
    nameOf(t) = "Fr"
  ) and
  not nameOf(t) =
    [
      // A share *of a signature* is published, so it's non-secret. Excluded by exact name because
      // `BlsSkShare` and `RawShare` match the same Share substring and do carry secret scalars.
      "BlsSigShare",
      "Bls24SigShare",
      // A share *of a public key* is the point the quorum publishes for a participant, and what it
      // recovers to is the master key, which is also public.
      "BlsPkShare",
      "Bls24PkShare",
      // The identifier a share is issued against is the participant's, known to every member of the
      // quorum; only the scalar the share carries is secret.
      "BlsShareId",
      // The C bindings' mirror of `BlsShareId`.
      "ShareId",
      // A masternode's owner payouts and the shares of its collateral hold public scripts, key ids
      // and amounts.
      "PayoutShare",
      "CollateralShare",
      // A share's reward update holds a public script and signature.
      "ProUpShareTx",
      // Serde artifact to deserialize a tagged enum.
      "__Seed"
    ]
}

/** Holds if `name` is a trait whose methods must have a body in exactly one layer. */
predicate isMutexTrait(string name) { name = "BlsScheme" }
