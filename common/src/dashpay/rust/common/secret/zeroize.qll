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
private import codeql.rust.internal.typeinference.Type as T
private import codeql.rust.internal.typeinference.TypeInference as TI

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

/** Holds if the method `d` erases, in its own body, something `self` holds. */
private predicate erasesOwn(Function d) {
  exists(Call c | c.getEnclosingCallable() = d | heldBySelf(erasedBy(c), d))
}

/**
 * Holds if `e` is `self` of `d`, part of it, or a binding that a pattern takes
 * from it, or from what it lends through a chain of method calls.
 *
 * A binding that holds a copy is not counted: an array, a scalar, a tuple or a
 * `Copy` type, or one of a chain with `clone` in it. Nor is one assigned again.
 */
private predicate heldBySelf(Expr e, Function d) {
  exists(Variable v | v = selfRoot(e).getVariable() |
    v.getSelfParam() = d.getSelfParam()
    or
    exists(Pat whole, Expr source |
      v.getPat().getParentNode*() = whole and
      bindsFrom(whole, source) and
      not copiedOut(v.getPat(), whole, source) and
      not exists(BinaryExpr set | set.getOperatorName() = "=" | set.getLhs() = v.getAnAccess())
    |
      source.(VariableAccess).getVariable().getSelfParam() = d.getSelfParam()
      or
      heldBySelf(source.(RefExpr).getExpr(), d)
      or
      heldBySelf(lentBy(source), d)
      or
      // `mem::take(&mut self.0)` and `mem::replace(&mut self.0, ..)`.
      movedOutOf(source) and heldBySelf(source.(CallExpr).getArgList().getArg(0), d)
    )
  )
}

/**
 * Gets the variable at the root of `e`, through projections, borrows, derefs
 * and method calls that lend, but not one that copies.
 */
private VariableAccess selfRoot(Expr e) {
  result = e
  or
  result =
    selfRoot([
        e.(FieldExpr).getContainer(), e.(IndexExpr).getBase(), e.(RefExpr).getExpr(),
        e.(ParenExpr).getExpr(), e.(DerefExpr).getExpr()
      ])
  or
  not e.(MethodCallExpr).getIdentifier().getText() =
    ["clone", "cloned", "copied", "to_vec", "to_owned"] and
  result = selfRoot(e.(MethodCallExpr).getReceiver())
}

/**
 * Holds if `p`, within the pattern `whole` over `source`, binds a copy.
 *
 * A pattern over `self` borrows what it names, unless a `&` in it takes the
 * value itself. Inference gives such a borrow the type of the field.
 */
bindingset[p, whole, source]
private predicate copiedOut(Pat p, Pat whole, Expr source) {
  holdsCopy(p) and
  not movedOutOf(source) and
  (
    not exists(source.(VariableAccess).getVariable().getSelfParam())
    or
    exists(RefPat deref | deref.getParentNode*() = whole and p.getParentNode+() = deref)
  )
}

/**
 * Holds if `e` moves a value out of where it was and leaves another, as
 * `take` or `mem::replace` do. What it gives is that value, not a copy.
 */
bindingset[e]
private predicate movedOutOf(Expr e) {
  lentBy(e).(MethodCallExpr).getIdentifier().getText() = ["take", "replace"]
  or
  calledName(e) = ["take", "replace"]
}

/** Holds if `p` binds a copy of what it is taken from, not a borrow of it. */
bindingset[p]
private predicate holdsCopy(Pat p) {
  arrayTyped(p) or scalarTyped(p) or copyTyped(p) or TI::inferType(p) instanceof T::TupleType
}

/** Holds if the pattern `whole` binds from what `e` gives. */
private predicate bindsFrom(Pat whole, Expr e) {
  exists(LetStmt let | let.getPat() = whole and let.getInitializer() = e)
  or
  exists(LetExpr let | let.getPat() = whole and let.getScrutinee() = e)
  or
  exists(MatchExpr m | m.getMatchArmList().getAnArm().getPat() = whole and m.getScrutinee() = e)
  or
  exists(ForExpr loop | loop.getPat() = whole and loop.getIterable() = e)
}

/** Gets `e`, or what a chain of method calls that lend starts from. */
private Expr lentBy(Expr e) {
  result = e
  or
  not e.(MethodCallExpr).getIdentifier().getText() =
    ["clone", "cloned", "copied", "to_vec", "to_owned"] and
  result = lentBy(e.(MethodCallExpr).getReceiver())
}

/**
 * Holds if `t` declares that it erases, through `Zeroize` or `ZeroizeOnDrop`,
 * or a trait of either name.
 */
predicate declaresErase(TypeItem t) {
  exists(string trait | trait = ["zeroize::Zeroize", "zeroize::ZeroizeOnDrop"] |
    isWorkspaceFile(fileOf(t)) and
    (hasTrait(t, trait) or implementsTraitNamed(t, trait))
  )
}

/**
 * Holds if `t` erases its own storage on drop.
 *
 * `Zeroize` alone offers the method and wipes nothing by itself. A bare `Drop`
 * impl proves nothing either, so its body must erase something `self` holds.
 */
predicate wipesSelf(TypeItem t) {
  isWorkspaceFile(fileOf(t)) and
  (implementsTrait(t, "zeroize::ZeroizeOnDrop") or surelyDerives(t, "ZeroizeOnDrop"))
  or
  exists(Function d | d = methodOf(t, "core::ops::drop::Drop", "drop") |
    isWorkspaceFile(fileOf(d)) and erasesOwn(d)
    or
    dropErasesWhole(t, d)
    or
    callsEraseMethod(d) and not underCfg(d)
  )
}

/**
 * Holds if the dependency type at `path` erases itself on drop.
 *
 * The extractor leaves dependency bodies out, so a type that erases in its
 * `Drop` and declares no marker needs a row. Rows live in
 * `defaults.model.yml`.
 */
extensible predicate erasingTypes(string path);

/** A path an `erasingTypes` row names. */
private class ErasingType extends TypePath {
  ErasingType() { erasingTypes(this) }
}

/**
 * Holds if the dependency type `t` erases itself on drop.
 *
 * It implements `ZeroizeOnDrop` whatever it holds, one derive gives it both
 * `Zeroize` and `Drop`, or a row names it. An impl that asks the same of a
 * parameter, as `Option` does, promises nothing.
 */
predicate externalWiper(TypeItem t) {
  t = itemOf(any(ErasingType p))
  or
  not isWorkspaceFile(fileOf(t)) and
  (
    exists(Impl i | i.getSelf() = t and isZeroizeOnDrop(i.getTrait()) |
      not exists(TypeBound b | isZeroizeOnDrop(boundTrait(b)) |
        b.getParentNode+() = [i.getGenericParamList().(AstNode), i.getWhereClause()]
      )
    )
    or
    exists(MacroItems e | e = t.getADeriveMacroExpansion() |
      derivedTrait(e) = "zeroize::Zeroize" and derivedTrait(e) = "core::ops::drop::Drop"
    )
  )
}

/** Gets the path of a trait that an impl in the expansion `e` implements. */
private string derivedTrait(MacroItems e) {
  result = e.getItem(_).(Impl).getTrait().getCanonicalPath()
}

/** Holds if `t` is the `ZeroizeOnDrop` trait of the `zeroize` crate. */
private predicate isZeroizeOnDrop(Trait t) { t.getCanonicalPath() = "zeroize::ZeroizeOnDrop" }

/** Gets the trait the bound `b` names. */
private Trait boundTrait(TypeBound b) {
  result = resolvePath(b.getTypeRepr().(PathTypeRepr).getPath())
}

/**
 * Holds if the dependency type at `path` is raw storage, as an array is.
 *
 * It erases nothing on drop, and a secret in it is the holder's to erase. A
 * type that derefs to a slice needs no row. Rows live in `defaults.model.yml`.
 */
extensible predicate storageTypes(string path);

/** A path a `storageTypes` row names. */
private class StorageType extends TypePath {
  StorageType() { storageTypes(this) }
}

/** Holds if a `storageTypes` row names the dependency type `t`. */
predicate storageRow(TypeItem t) { t = itemOf(any(StorageType p)) }

/**
 * Holds if the dependency type `t` is raw storage: it derefs to a slice, or a
 * row names it.
 */
predicate storageType(TypeItem t) {
  storageRow(t)
  or
  not isWorkspaceFile(fileOf(t)) and
  exists(Impl i, TypeAlias target |
    i.getSelf() = t and
    i.getTrait().getCanonicalPath() = "core::ops::deref::Deref" and
    target = implItem(i) and
    target.getName().getText() = "Target" and
    target.getTypeRepr() instanceof SliceTypeRepr
  )
}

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
private class EraseMethod extends FunctionPath {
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
 * Holds if `p` binds a local, more than a scalar, that the code erases by
 * hand, which declares it secret.
 */
predicate erasedByHand(Pat p) { wipedLocal(p) and not scalarTyped(p) }

/**
 * Holds if `e` reads a local wrapped in `Zeroizing`, which declares it secret.
 */
predicate zeroizingTyped(Expr e) {
  e instanceof VariableAccess and inferredItem(e) instanceof ZeroizingStruct
}
