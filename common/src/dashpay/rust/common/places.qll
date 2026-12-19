/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Reads places and locals. This covers what a local is projected
 *              from, where it goes and what is called on it.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.traits
import dashpay.rust.common.types
import rust
private import codeql.rust.frameworks.stdlib.Stdlib
private import codeql.rust.internal.PathResolution

/**
 * Gets the place `e` projects from.
 *
 * A write or a wipe through a field, an element or a borrow lands in the
 * storage of the local underneath, so that local is what answers for it.
 */
Expr placeRoot(Expr e) {
  result = e and e instanceof VariableAccess
  or
  result = placeRoot(e.(FieldExpr).getContainer())
  or
  result = placeRoot(e.(IndexExpr).getBase())
  or
  result = placeRoot(e.(RefExpr).getExpr())
  or
  result = placeRoot(e.(ParenExpr).getExpr())
}

/** Gets an access of the local bound by `p`. */
VariableAccess accessOf(Pat p) { result = any(Variable v | v.getPat() = p).getAnAccess() }

/**
 * Holds if `e` is what `f` returns, as the operand of a `return` or as the
 * body's tail.
 */
predicate returnsExpr(Callable f, Expr e) {
  e = f.(Function).getFunctionBody().getStmtList().getTailExpr()
  or
  exists(ReturnExpr r | r.getEnclosingCallable() = f and e = r.getExpr())
}

/**
 * Holds if `e` is what `f` returns, by `return`, as the tail, or as the tail
 * of a block, branch or arm that is itself returned. A `return` inside a
 * closure returns from the closure, not from `f`.
 */
predicate returnedValue(Callable f, Expr e) {
  returnsExpr(f, e)
  or
  exists(BlockExpr b | returnedValue(f, b) and e = b.getStmtList().getTailExpr())
  or
  exists(IfExpr i | returnedValue(f, i) and e = [i.getThen().(Expr), i.getElse()])
  or
  exists(MatchExpr m | returnedValue(f, m) and e = m.getMatchArmList().getAnArm().getExpr())
}

/**
 * Holds if `mc` takes its receiver by value and hands its storage on.
 *
 * A method that returns numbers or nothing has nowhere to hand it, and one
 * that returns a borrow or an iterator strands it. The local still answers for
 * those. An unresolved call is judged by an `into_` name.
 */
private predicate consumesReceiver(MethodCallExpr mc) {
  exists(Function f | f = mc.getStaticTarget() and takesValue(f) |
    exists(f.getRetType().getTypeRepr()) and
    ((isWorkspaceFile(fileOf(f)) and exists(f.getFunctionBody())) implies keepsSelf(f)) and
    not carriesNoStorage(f.getRetType().getTypeRepr()) and
    not exists(TypeRepr part | part.getParentNode*() = f.getRetType().getTypeRepr() |
      part instanceof RefTypeRepr or part instanceof ImplTraitTypeRepr
    ) and
    not exists(Function g | f = g or f.implements(g) |
      g = any(IntoIteratorTrait t).getAssocItemList().getAnAssocItem()
      or
      // `try_into` makes an array of a `Vec` by copying, and frees the `Vec`.
      g =
        any(Trait t | t.getCanonicalPath() = ["core::cmp::Ord", "core::convert::TryInto"])
            .getAssocItemList()
            .getAnAssocItem()
    )
  )
  or
  not exists(mc.getStaticTarget()) and
  mc.getIdentifier().getText().matches("into\\_%") and
  not mc.getIdentifier().getText() = "into_iter"
}

/**
 * Holds if the body of `f` moves `self`, or a field of it that is more than a
 * scalar, somewhere other than into `drop`.
 *
 * Without that, what `f` returns is storage of its own.
 */
private predicate keepsSelf(Function f) {
  exists(VariableAccess self, Expr moved |
    self.getVariable().getSelfParam() = f.getSelfParam() and
    moved = partOf(self) and
    (moved = self or not scalarTyped(moved))
  |
    returnedValue(f, moved)
    or
    exists(CallExpr c | moved = c.getArgList().getAnArg() and not calledName(c) = "drop")
    or
    moved = any(MethodCallExpr mc).getArgList().getAnArg()
    or
    moved = any(StructExprField field).getExpr()
    or
    moved = any(TupleExpr te).getAField()
    or
    moved = any(ArrayListExpr list).getExpr(_)
    or
    exists(BinaryExpr be | be.getOperatorName() = "=" and moved = be.getRhs())
    or
    moved = any(LetStmt let).getInitializer()
    or
    moved = any(MatchExpr m).getScrutinee()
    or
    moved = any(MethodCallExpr mc | consumesReceiver(mc)).getReceiver()
  )
}

/** Gets `e`, or a field at any depth of it. */
private Expr partOf(VariableAccess e) {
  result = e or result.(FieldExpr).getContainer() = partOf(e)
}

/** Holds if `f` takes `self` itself, and not a borrow written as its type. */
private predicate takesValue(Function f) {
  exists(SelfParam sp | sp = f.getSelfParam() |
    not sp.isRef() and not sp.getTypeRepr() instanceof RefTypeRepr
  ) and
  not exists(Impl i | f = implItem(i) and i.getSelfTy() instanceof RefTypeRepr)
}

/**
 * Holds if the local bound by `p` is consumed in place, moved by value into a
 * call, a struct literal or the tail of a block, rather than left behind. A
 * `return` does not count as a move here.
 */
predicate movedOut(Pat p) {
  accessOf(p) =
    [
      any(Call c).getAPositionalArgument(), any(StructExprField f).getExpr(),
      any(BlockExpr b).getStmtList().getTailExpr(),
      any(MethodCallExpr mc | consumesReceiver(mc)).getReceiver()
    ]
}

/**
 * Gets a method call on the local bound by `p`, or on a place projected from
 * it.
 */
MethodCallExpr callOn(Pat p) { placeRoot(result.getReceiver()) = accessOf(p) }

/** Holds if `method` is called on the local bound by `p`. */
predicate callsOn(Pat p, string method) { callOn(p).getIdentifier().getText() = method }

/**
 * Gets a part that the constructor `e` takes: a tuple, an array, a struct or
 * a variant.
 */
Expr builtPart(Expr e) {
  result = e.(TupleExpr).getAField()
  or
  result = e.(ArrayListExpr).getAnExpr()
  or
  result = e.(StructExpr).getStructExprFieldList().getAField().getExpr()
  or
  result = [e.(TupleStructExpr), e.(TupleVariantExpr).(CallExpr)].getArgList().getAnArg()
}

/**
 * Gets a type built with `va` as a field, as in `Self(va)`, `Name(va)` or
 * `Name { field: va }`.
 *
 * The constructor is resolved, so a function named like the type is not taken
 * for it.
 */
TypeItem constructedWith(VariableAccess va) {
  exists(CallExpr c | va = c.getArgList().getAnArg() and result = inferredItem(c) |
    resolvePath(calledPath(c)) = result and isWorkspaceFile(fileOf(result))
  )
  or
  exists(StructExpr se |
    va = se.getStructExprFieldList().getAField().getExpr() and result = inferredItem(se)
  )
}

/**
 * Holds if `call` goes to a dependency, whose body the extractor leaves out,
 * to a declaration with no body, or to a target that inference cannot pin
 * down.
 *
 * Its result is assumed to carry whatever its arguments carried.
 */
predicate opaqueCall(Call call) {
  exists(Function f | f = call.getStaticTarget() |
    not isWorkspaceFile(fileOf(f)) or not exists(f.getFunctionBody())
  )
  or
  not exists(call.getStaticTarget())
}

/**
 * Gets the place an out-parameter `arg` writes to.
 *
 * A raw pointer handed to a backend, `x.as_mut_ptr()`, writes into `x` as a
 * `&mut x` would, so both lend the same place.
 */
private Expr outParamPlace(Expr arg) {
  arg.(RefExpr).isMut() and result = arg.(RefExpr).getExpr()
  or
  arg.(MethodCallExpr).getIdentifier().getText() = ["as_mut_ptr", "as_mut"] and
  result = arg.(MethodCallExpr).getReceiver()
}

/**
 * Holds if the opaque call `call` taking `arg` may carry it into `to`.
 *
 * `to` is the call's result, or an access of a local lent to the call for
 * writing. A local is lent through an out-parameter or as the receiver, as
 * `copy_from_slice` does.
 */
predicate opaqueStepVia(Call call, Expr arg, Expr to) {
  opaqueCall(call) and
  arg = call.getAnArgument() and
  (
    to = call
    or
    // The write goes through another argument, never through `arg`.
    exists(Expr lent, Expr place |
      lent = call.getAnArgument() and
      lent != arg and
      (
        place = outParamPlace(lent)
        or
        // Only when no other argument is lent for writing. A call such as
        // `rng.fill_bytes(&mut buf)` fills the argument, not the receiver.
        place = lent and
        lent = call.(MethodCall).getReceiver() and
        not exists(Expr other |
          other = call.getAnArgument() and
          other != lent and
          exists(outParamPlace(other))
        )
      )
    |
      to = placeRoot(place).(VariableAccess).getVariable().getAnAccess()
    )
  )
}

/**
 * Holds if the path call `c` goes to `f`.
 *
 * Inference leaves `c` unresolved, or pins it to a dependency's trait method,
 * as it may for `Type::from_repr`.
 *
 * `f` is a workspace method of the type the path resolves to. It implements
 * that trait method or, left unresolved, has the name called.
 */
predicate pathCallTarget(CallExpr c, Function f) {
  not isWorkspaceFile(fileOf(c.(Call).getStaticTarget())) and
  isWorkspaceFile(fileOf(f)) and
  exists(Impl i | f = implItem(i) | i.getSelf() = resolvePath(calledPath(c).getQualifier())) and
  (
    f.implements(c.(Call).getStaticTarget())
    or
    not exists(c.(Call).getStaticTarget()) and nameOf(f) = calledName(c)
  )
}
