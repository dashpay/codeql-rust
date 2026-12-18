/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Reads what the `zeroize` crate does to a type or a function.
 *              This covers types that erase themselves, and erasing by hand.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.paths
import dashpay.rust.common.places
import dashpay.rust.common.policy
import dashpay.rust.common.secret.whole
import dashpay.rust.common.traits
import dashpay.rust.common.types
import rust
private import codeql.rust.internal.PathResolution

/**
 * Holds if `c` calls the `zeroize` of the `zeroize` crate, or an impl of it.
 *
 * Another function of that name is only a name. A call that inference leaves
 * open counts only if no such function is in the workspace.
 */
private predicate zeroizeCall(Call c) {
  exists(Function erase | erase.getCanonicalPath() = "<zeroize::Zeroize>::zeroize" |
    c.getStaticTarget() = erase
    or
    c.getStaticTarget().implements(erase)
    or
    not exists(c.getStaticTarget()) and
    [c.(MethodCallExpr).getIdentifier().getText(), calledName(c)] = "zeroize" and
    not exists(Function own | isWorkspaceFile(fileOf(own)) and nameOf(own) = "zeroize" |
      not own.implements(erase)
    )
  )
}

/** Gets what `c` is called on: its receiver, or else its first argument. */
private Expr calledOn(Call c) {
  result = c.(MethodCallExpr).getReceiver()
  or
  result = c.(CallExpr).getArgList().getArg(0)
}

/**
 * Gets what `c` erases: what an erase of `zeroize`, or a method that a row
 * names, is called on.
 *
 * A helper of the workspace counts only by its body, as `whole.qll` reads it.
 */
Expr erasedBy(Call c) {
  (zeroizeCall(c) or c.getStaticTarget() = itemOf(any(EraseMethod m))) and
  result = calledOn(c)
}

/**
 * Holds if `f` erases something in its own body.
 *
 * A closure may never run, so an erase in one does not count.
 */
predicate erasesSomething(Function f) {
  any(Call c | exists(erasedBy(c))).getEnclosingCallable() = f
}

/** Holds if `t` declares that it erases, through `Zeroize` or `ZeroizeOnDrop`. */
predicate declaresErase(TypeItem t) {
  isWorkspaceFile(fileOf(t)) and hasTrait(t, ["Zeroize", "ZeroizeOnDrop"])
}

/**
 * Holds if `t` erases its own storage on drop.
 *
 * `Zeroize` alone offers the method and wipes nothing by itself. A bare `Drop`
 * impl proves nothing either, so its body must erase something.
 */
predicate wipesSelf(TypeItem t) {
  isWorkspaceFile(fileOf(t)) and hasTrait(t, "ZeroizeOnDrop")
  or
  exists(Function d | d = methodOf(t, "Drop", "drop") |
    isWorkspaceFile(fileOf(d)) and erasesSomething(d)
    or
    dropErasesWhole(t, d)
    or
    callsEraseMethod(d) and not underCfg(d)
  )
}

/**
 * Holds if the dependency type at `path` erases itself on drop.
 *
 * The extractor leaves dependency bodies out. Rows live in `defaults.model.yml`.
 */
extensible predicate erasingTypes(string path);

/** A path an `erasingTypes` row names. */
private class ErasingType extends ModelPath {
  ErasingType() { erasingTypes(this) }
}

/** Holds if the dependency type `t` erases itself on drop. */
predicate externalWiper(TypeItem t) { t = itemOf(any(ErasingType p)) }

/**
 * Holds if the dependency type at `path` is raw storage, as an array is.
 *
 * It erases nothing on drop, and a secret in it is the holder's to erase.
 * Rows live in `defaults.model.yml`.
 */
extensible predicate storageTypes(string path);

/** A path a `storageTypes` row names. */
private class StorageType extends ModelPath {
  StorageType() { storageTypes(this) }
}

/** Holds if the dependency type `t` is raw storage. */
predicate storageType(TypeItem t) { t = itemOf(any(StorageType p)) }

/** Holds if `t` erases its own storage, without delegating to a field. */
predicate wipesDirectly(TypeItem t) {
  wipesSelf(t)
  or
  externalWiper(t)
}

/** Holds if `p` names `Zeroizing::new`. */
predicate zeroizingNew(Path p) {
  resolvePath(p).(Function).getCanonicalPath() = "<zeroize::Zeroizing>::new"
  or
  not exists(resolvePath(p)) and
  pathName(p) = "new" and
  pathQualifierName(p) = "Zeroizing"
}

/** Holds if `f` stages secret material through a wiping wrapper. */
predicate wipesInBody(Function f) {
  erasesSomething(f)
  or
  exists(IdentPat p | erasedByStep(p, _) and not scalarTyped(p) and enclosingFunction(p) = f)
  or
  exists(PathExpr pe | pe.getEnclosingCallable() = f and zeroizingNew(pe.getPath()))
}

/**
 * Holds if calling the method at `path` on a value erases it.
 *
 * This covers erases that are not named `zeroize`. Rows live in
 * `defaults.model.yml`.
 */
extensible predicate allowEraseMethods(string path);

/** A path an `allowEraseMethods` row names. */
private class EraseMethod extends ModelPath {
  EraseMethod() { allowEraseMethods(this) }
}

/** Holds if `d` starts by calling an erase that a row names, on `self`. */
private predicate callsEraseMethod(Function d) {
  exists(Call c, VariableAccess self |
    c = d.getFunctionBody().getStmtList().getStatement(0).(ExprStmt).getExpr()
    or
    d.getFunctionBody().getStmtList().getNumberOfStatements() = 0 and
    c = d.getFunctionBody().getStmtList().getTailExpr()
  |
    c.getStaticTarget() = itemOf(any(EraseMethod m)) and
    self = [c.(MethodCallExpr).getReceiver(), c.(CallExpr).getArgList().getArg(0)] and
    self.getVariable().getSelfParam() = d.getSelfParam()
  )
}

/** Holds if the local bound by `p`, or part of it, is wiped by hand. */
predicate wipedLocal(Pat p) {
  placeRoot(erasedBy(_)) = accessOf(p)
  or
  erasedByStep(p, _)
}

/**
 * Holds if `e` reads a local wrapped in `Zeroizing`, which declares it secret.
 */
predicate zeroizingTyped(Expr e) {
  e instanceof VariableAccess and inferredItem(e) instanceof ZeroizingStruct
}
