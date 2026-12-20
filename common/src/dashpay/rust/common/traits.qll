/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Helpers for inspecting trait impls and derive macros.
 */

import dashpay.rust.common.ast
import rust

/** Gets the path from an impl block's trait reference. */
private Path writtenTraitPath(Impl i) { result = i.getTraitTy().(PathTypeRepr).getPath() }

/**
 * Gets the trait name from an impl block's trait reference.
 *
 * Prefers the resolved `Trait` item so an aliased or fully qualified path
 * still reports the trait's own name, falling back to the written path when
 * the trait lives in a crate the extractor did not resolve.
 */
string implTraitName(Impl i) {
  result = nameOf(i.getTrait())
  or
  not exists(i.getTrait()) and
  result = pathName(writtenTraitPath(i))
}

/**
 * Gets the canonical path of the trait `i` implements, such as
 * `core::fmt::Debug`. A trait that does not resolve has none.
 */
string implTraitPath(Impl i) { result = implTrait(i).getCanonicalPath() }

/** Gets the type name from an impl block's self type. */
string implSelfName(Impl i) { result = pathName(i.getSelfTy().(PathTypeRepr).getPath()) }

/** Gets an item declared in `i`'s associated item list. */
AssocItem implItem(Impl i) { result = i.getAssocItemList().getAnAssocItem() }

/** Gets a method defined in `i`'s associated item list. */
private Function implMethod(Impl i) { result = implItem(i) }

/** Gets an impl for `t` of the trait at the canonical path `trait`. */
private Impl traitImpl(TypeItem t, string trait) {
  result.getSelf() = t and implTraitPath(result) = trait
}

/** Gets the method `name` that `t`'s impl of the trait `trait` defines. */
Function methodOf(TypeItem t, string trait, string name) {
  result = implMethod(traitImpl(t, trait)) and nameOf(result) = name
}

/**
 * Holds if `f` is reachable from outside its crate.
 *
 * It is bare `pub`, or a method of a trait that is foreign, bare `pub` or
 * unresolved.
 */
predicate exposedFunction(Function f) {
  isBarePublic(f.getVisibility())
  or
  exists(Impl i | f = implMethod(i) and exists(i.getTraitTy()) |
    not exists(implTrait(i))
    or
    exists(Trait t | t = implTrait(i) |
      not isWorkspaceFile(fileOf(t)) or isBarePublic(t.getVisibility())
    )
  )
}

/** Holds if `t` has a derived impl of the trait `trait`. */
predicate hasDerivedImpl(TypeItem t, string trait) {
  traitImpl(t, trait) = t.getADeriveMacroExpansion().getItem(_)
}

/**
 * Holds if `t` implements the trait at the canonical path `trait`.
 *
 * A trait of the same name elsewhere is not it. The self type is resolved, so
 * generic impls, impls in another module and impls a macro writes all count.
 */
predicate implementsTrait(TypeItem t, string trait) { exists(traitImpl(t, trait)) }

/**
 * Holds if `t` implements a trait with the last name of `trait`, resolved or
 * not. A name may add a type to a rule, never clear one.
 */
bindingset[trait]
predicate implementsTraitNamed(TypeItem t, string trait) {
  exists(Impl i | i.getSelf() = t | implTraitName(i) = trait.regexpCapture("(.*::)?(\\w+)", 2))
}
