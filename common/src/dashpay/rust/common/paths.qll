/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Resolves the item paths that model rows name. A path is
 *              absolute, from the crate down. One item may have several, as a
 *              `pub use` spells it again.
 */

import rust
private import codeql.rust.internal.PathResolution

/**
 * An item path a model row names, as `crate::module::Item`.
 *
 * The first segment is a crate and never a module, so `secp256k1::SecretKey`
 * is the dependency's type and a workspace type is spelled the same way, as
 * `dash_pkc::bls::scalar::Fr`. Rows join by extending this class.
 */
abstract class ModelPath extends string {
  bindingset[this]
  ModelPath() { any() }
}

/** Gets segment `i` of `p`. */
private string segment(ModelPath p, int i) { result = p.splitAt("::", i) }

/** Gets the number of segments of `p`. */
private int segments(ModelPath p) { result = count(int i | exists(segment(p, i))) }

/**
 * Gets what the first `i + 1` segments of `p` name.
 *
 * A crate is only ever the first segment, so a re-export of a crate, such as
 * `dash_pkc::__deps::secp256k1`, does not spell a second path to its items.
 */
private ItemNode prefixItem(ModelPath p, int i) {
  i = 0 and result.(CrateItemNode).getName() = segment(p, 0)
  or
  i > 0 and
  result = prefixItem(p, i - 1).getASuccessor(segment(p, i)) and
  not result instanceof CrateItemNode and
  not result instanceof ExternCrateItemNode
}

/** Gets the item `n` stands for, through any chain of type aliases. */
private ItemNode aliased(ItemNode n) {
  not n instanceof TypeAlias and result = n
  or
  result = aliased(resolvePath(n.(TypeAlias).getTypeRepr().(PathTypeRepr).getPath()))
}

/**
 * Gets the item `p` names, in every version of its crate. An alias names what
 * it stands for, and a crate or a module is no item.
 */
Item itemOf(ModelPath p) {
  result = aliased(prefixItem(p, segments(p) - 1)) and not result instanceof Module
}

/**
 * A model path that must name an item. Rows join by extending this class, so
 * that a scope row for the same path does not hide a module named here.
 */
abstract class ItemPath extends ModelPath {
  bindingset[this]
  ItemPath() { any() }
}

/** A model path that must name a type. Rows join by extending it. */
abstract class TypePath extends ItemPath {
  bindingset[this]
  TypePath() { any() }
}

/** A model path that must name a function. Rows join by extending it. */
abstract class FunctionPath extends ItemPath {
  bindingset[this]
  FunctionPath() { any() }
}

/**
 * Holds if the row `p` names an item, but no `kind`, which its hook takes.
 * Such a row does nothing.
 */
predicate wrongKindRow(ItemPath p, string kind) {
  exists(itemOf(p)) and
  (
    p instanceof TypePath and not itemOf(p) instanceof TypeItem and kind = "type"
    or
    p instanceof FunctionPath and not itemOf(p) instanceof Function and kind = "function"
  )
}

/**
 * A model path that may also name a module or a crate, which stands for every
 * item in it. Rows join by extending this class.
 */
abstract class ScopePath extends ModelPath {
  bindingset[this]
  ScopePath() { any() }
}

/** Gets the item, module or crate `p` names. */
ItemNode scopeOf(ScopePath p) { result = aliased(prefixItem(p, segments(p) - 1)) }

/** Gets what holds `i`: its parent, the `mod` that loads it or its crate. */
private ItemNode holderOf(ItemNode i) {
  result = i.getImmediateParent()
  or
  fileImport(result, i)
  or
  i = result.(CrateItemNode).getSourceFile()
}

/** Gets what `p` names, or an item anywhere within it. */
ItemNode itemWithin(ScopePath p) {
  result = scopeOf(p)
  or
  holderOf(result) = itemWithin(p)
}

/**
 * Holds if the first segment of `p` names no crate in the database. A crate
 * spelt with `-` for `_`, or one the build leaves out, looks the same.
 */
predicate crateMissing(ModelPath p) { not exists(prefixItem(p, 0)) }

/** Holds if the first segment of `p` names a crate of the workspace. */
predicate workspaceRow(ModelPath p) {
  exists(prefixItem(p, 0).(CrateItemNode).getASourceFile().getFile().getRelativePath())
}

/**
 * Gets what every segment of `p` but the last names, if it is in the database.
 *
 * A row whose parent resolves but whose own item does not names something
 * missing from it. A row whose parent is missing names a crate or a module this
 * database does not hold.
 */
ItemNode parentOfPath(ModelPath p) { result = prefixItem(p, segments(p) - 2) }

/**
 * Holds if the model row path `p` names no item of a workspace crate, though
 * the module holding it is in the database. A row for a crate the workspace
 * does not hold, or holds only as a dependency, names nothing here.
 */
predicate danglingRow(ModelPath p) {
  not exists(itemOf(p)) and
  (not exists(scopeOf(p)) or p instanceof ItemPath) and
  exists(parentOfPath(p)) and
  workspaceRow(p)
}
