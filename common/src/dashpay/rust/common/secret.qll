/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Rules over secret types. They must erase themselves, redact
 *              their contents, compare in constant time and stay off growable
 *              buffers.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.filters
import dashpay.rust.common.places
import dashpay.rust.common.secret.constant_time
import dashpay.rust.common.secret.subtle
import dashpay.rust.common.secret.zeroize
import dashpay.rust.common.traits
import dashpay.rust.common.types
import rust
import codeql.rust.controlflow.ControlFlowGraph
private import codeql.rust.frameworks.stdlib.Builtins as Builtins
private import codeql.rust.frameworks.stdlib.Stdlib
private import codeql.rust.internal.typeinference.Type as T
private import codeql.rust.internal.typeinference.TypeInference as TI

/**
 * What a codebase decides about its secrets.
 *
 * It names the types that are secret by name, and the files the rules cover.
 */
signature module SecretPolicySig {
  /** Holds if `t` is declared secret. */
  predicate declaredSecret(TypeItem t);

  /** Holds if `f` is a file the secret rules cover. */
  predicate enforcedFile(File f);

  /** Gets the unit holding `f`, such as its crate. */
  string unitOf(File f);
}

/**
 * Holds if `tr` names a heap-growable container.
 *
 * A `Vec` or `String` can reallocate while being filled, stranding a copy at
 * the old allocation that drop-time wiping cannot reach.
 */
predicate growableType(FieldTypeRepr tr) {
  exists(TypeItem t | t = tr.getItem() |
    t instanceof Vec
    or
    t instanceof StringStruct
    or
    t.(Addressable).getCanonicalPath() =
      [
        "alloc::collections::vec_deque::VecDeque", "alloc::collections::btree::map::BTreeMap",
        "alloc::collections::btree::set::BTreeSet", "alloc::collections::binary_heap::BinaryHeap"
      ]
  )
}

/**
 * Holds if `f` decides something with a short-circuiting adapter, named `how`.
 *
 * Such adapters walk only as far as the first byte that settles the answer.
 */
predicate stopsEarly(Function f, string how) {
  exists(MethodCallExpr mc, string name |
    mc.getEnclosingCallable() = f and
    name = mc.getIdentifier().getText() and
    name = ["all", "any", "position", "find", "contains", "starts_with", "ends_with"] and
    how = name + "()"
  )
}

/**
 * Holds if what the rule `rule` finds in the function or type at `path` is
 * ignored until fixed. A rule is a query id, and an empty one stands for all.
 *
 * Rows live in `defaults.model.yml`.
 */
extensible predicate ignoreLeak(string path, string rule);

/** A path an `ignoreLeak` row names. */
private class IgnoreLeakPath extends ItemPath {
  IgnoreLeakPath() { ignoreLeak(this, _) }
}

/** Holds if `id` is the id of a query that an `ignoreLeak` row may name. */
private predicate leakRule(string id) {
  id =
    [
      "rust/subtle/secret-compared-with-eq", "rust/subtle/secret-decides-control",
      "rust/subtle/secret-test-stops-early", "rust/subtle/secret-type-variable-time-eq",
      "rust/zeroize/secret-copied-out-of-zeroizing", "rust/zeroize/secret-in-unwiped-local",
      "rust/zeroize/secret-on-growable-buffer", "rust/zeroize/secret-returned-as-bare-bytes",
      "rust/zeroize/secret-type-never-wiped", "rust/zeroize/secret-type-not-redacted",
      "rust/zeroize/unsound-flat-wipe", "rust/zeroize/wipe-skipped-by-try",
      "rust/zeroize/wiping-function-returns-bare-bytes"
    ]
}

/** Holds if the `ignoreLeak` row `path`, `rule` names no query. */
predicate strayRuleRow(string path, string rule) {
  ignoreLeak(path, rule) and rule != "" and not leakRule(rule)
}

/**
 * Holds if `f` comes from a derive.
 *
 * Its bindings borrow the fields they name, while inference gives them the
 * field's own type.
 */
predicate derivedFunction(Function f) {
  f = implItem(any(TypeItem t).getADeriveMacroExpansion().getItem(_).(Impl))
}

/**
 * Gets a part that `e` hands on as it is, where the bare bytes rule still
 * finds it: in a tuple, an array, `Some`, `Ok` or `CtOption::new`.
 */
private Expr carriedPart(Expr e) {
  result = e.(TupleExpr).getAField()
  or
  result = e.(ArrayListExpr).getAnExpr()
  or
  result = e.(ArrayRepeatExpr).getRepeatOperand()
  or
  e.(TupleVariantExpr).getVariant() = [any(OptionEnum o).getSome(), any(ResultEnum r).getOk()] and
  result = e.(CallExpr).getArgList().getAnArg()
  or
  ctOptionNew(calledPath(e)) and result = e.(CallExpr).getArgList().getAnArg()
}

/**
 * Holds if `f` returns `e`, at any depth of tuples, arrays, `Some`, `Ok` and
 * `CtOption::new`.
 */
private predicate handedBack(Callable f, Expr e) {
  returnedValue(f, e)
  or
  exists(Expr built | handedBack(f, built) and e = carriedPart(built))
}

/**
 * Holds if the callable binding the local `p` binds returns it bare.
 *
 * Wrapping it in `Some`, `Ok`, `CtOption`, a tuple or an array hands the
 * caller the same storage, so the local is not left behind.
 */
predicate returnedLocal(Pat p) { handedBack(p.getEnclosingCallable(), accessOf(p)) }

/** Gets the control flow node of `n`. */
private CfgNode cfgOf(AstNode n) { result.getAstNode() = n }

/** Holds if the pattern `whole` takes over what `e` holds, or parts of it. */
private predicate takesApart(Pat whole, Expr e) {
  exists(LetStmt s | s.getPat() = whole and s.getInitializer() = e)
  or
  exists(LetExpr l | l.getPat() = whole and l.getScrutinee() = e)
  or
  exists(MatchExpr m | m.getMatchArmList().getAnArm().getPat() = whole and m.getScrutinee() = e)
  or
  exists(ForExpr f | f.getPat() = whole and f.getIterable() = e)
}

/**
 * Holds if `p` binds a borrow of part of a value that its pattern matches
 * through a reference, with no `&` in the pattern to take the value itself.
 * Inference may give such a binding the type of the part.
 *
 * A `for` binds what the iterator yields, which may be owned.
 */
private predicate boundThroughBorrow(IdentPat p) {
  exists(Pat whole, Expr e | takesApart(whole, e) and whole = p.getParentNode*() |
    borrowTyped(e) and
    not whole = any(ForExpr f).getPat() and
    not exists(RefPat r | r = p.getParentNode+() and whole = r.getParentNode*())
  )
}

/** Holds if the `Option` that `p` binds holds a tuple with a scalar at `i`. */
private predicate holdsScalarAt(Pat p, int i) {
  exists(TI::TypePath tuple |
    tuple = TI::TypePath::singleton(TI::inferType(p).getPositionalTypeParameter(0)) and
    TI::inferType(p,
      tuple.append(TI::TypePath::singleton(TI::inferType(p, tuple).getPositionalTypeParameter(i))))
        .(T::DataType)
        .getTypeItem() instanceof ScalarItem
  )
}

/** Gets the binding that `wipe` erases whole, through borrows and derefs. */
private Expr erasedWhole(Call wipe) { result = wholeOf(erasedBy(wipe)) }

/** Gets `e` without the borrows, derefs and parentheses around it. */
private Expr wholeOf(Expr e) {
  result = e and
  not e instanceof RefExpr and
  not e instanceof DerefExpr and
  not e instanceof ParenExpr
  or
  result = wholeOf([e.(RefExpr).getExpr(), e.(DerefExpr).getExpr(), e.(ParenExpr).getExpr()])
}

/**
 * Holds if `wipe` erases `part`, the payload of the `Option` that `p` binds or
 * a part of its tuple, which `whole` takes apart in place.
 */
private predicate payloadPartWipe(Pat p, TupleStructPat whole, IdentPat part, Call wipe) {
  inferredItem(p) instanceof OptionEnum and
  exists(Expr source |
    takesApart(whole, source) and
    part = [whole.getField(0), whole.getField(0).(TuplePat).getAField()] and
    erasedWhole(wipe) = accessOf(part)
  |
    source.(RefExpr).isMut() and source.(RefExpr).getExpr() = accessOf(p)
    or
    source.(MethodCallExpr).getIdentifier().getText() = ["as_mut", "iter_mut"] and
    source.(MethodCallExpr).getReceiver() = accessOf(p)
    or
    part.isRef() and part.isMut() and source = accessOf(p)
  )
}

/** Holds if `wipe` erases what the `Option` that `p` binds holds, in place. */
private predicate payloadWipe(Pat p, Call wipe) {
  exists(TupleStructPat whole, IdentPat part | payloadPartWipe(p, whole, part, wipe) |
    // The payload itself, or one of its parts if each that is more than a
    // scalar is erased on every path.
    part = whole.getField(0)
    or
    exists(TuplePat parts | parts = whole.getField(0) |
      not parts.getAField() instanceof RestPat and
      forall(int i | exists(parts.getField(i)) |
        holdsScalarAt(p, i) or erasedOnEveryPath(parts.getField(i))
      )
    )
  )
}

/**
 * Holds if `n` runs after `part` is bound and before any erase of it, on some
 * path.
 */
private predicate partUnerasedAt(IdentPat part, CfgNode n) {
  erasedWhole(_) = accessOf(part) and n = cfgOf(part)
  or
  exists(CfgNode prev | partUnerasedAt(part, prev) |
    not erasedWhole(prev.getAstNode()) = accessOf(part) and n = prev.getASuccessor()
  )
}

/** Holds if every path from where `part` is bound to the exit erases it. */
private predicate erasedOnEveryPath(IdentPat part) {
  erasedWhole(_) = accessOf(part) and
  not exists(CfgNode n | partUnerasedAt(part, n) | not exists(n.getASuccessor()))
}

/**
 * Holds if `wipe` erases the local `p` binds by hand, or a part of what its
 * `Option` holds.
 */
private predicate wipeOf(IdentPat p, Expr wipe) {
  placeRoot(erasedBy(wipe)) = accessOf(p)
  or
  erasedByStep(p, wipe)
  or
  payloadPartWipe(p, _, _, wipe)
}

/**
 * Holds if `n` runs after the local `p` binds is declared and before any of
 * its wipes, on some path.
 *
 * A path is not followed past a wipe. In a loop body that wipes its local
 * before looping, the next iteration starts with nothing left to erase.
 */
private predicate unwipedAt(IdentPat p, CfgNode n) {
  wipeOf(p, _) and
  n = cfgOf(any(LetStmt decl | decl.getPat() = p)).getASuccessor()
  or
  exists(CfgNode prev | unwipedAt(p, prev) and not wipeOf(p, prev.getAstNode()) |
    n = prev.getASuccessor()
  )
}

/** Holds if a wipe of the local `p` binds is reachable from `n`. */
private predicate reachesWipe(IdentPat p, CfgNode n) {
  wipeOf(p, n.getAstNode())
  or
  reachesWipe(p, n.getASuccessor())
}

/**
 * Holds if `t` is a `?` the local `p` binds is live and unwiped at, on a path
 * that goes on to the `zeroize` that ends its life.
 *
 * The failing path leaves the function without reaching the erase. Paths are
 * read off the control flow graph, so a `?` in a closure, which leaves the
 * closure alone, is not counted. One inside the declaration binds nothing yet.
 */
predicate skipsWipe(IdentPat p, TryExpr t) {
  unwipedAt(p, cfgOf(t)) and
  reachesWipe(p, cfgOf(t)) and
  not t.getParentNode*() = any(LetStmt decl | decl.getPat() = p)
}

/** The secret handling rules over types under the policy `P`. */
module Secret<SecretPolicySig P> {
  /**
   * Holds if `t` holds secret material.
   *
   * That is a declared target, or a covered type with a field that holds one,
   * at any depth. A type holding a secret answers for it as the secret itself
   * does.
   */
  predicate heldSecret(TypeItem t) {
    P::declaredSecret(t)
    or
    P::enforcedFile(fileOf(t)) and
    heldSecret(mentionedItem(fieldTypeRepr(t)))
  }

  /**
   * Holds if `t` is a secret-bearing type.
   *
   * This keeps macro-generated items. A macro can mint secret bags wholesale,
   * and dropping them would leave those types unchecked.
   */
  predicate secretType(TypeItem t) {
    (heldSecret(t) or declaresErase(t)) and
    fileOf(t).fromSource() and
    not isTestCode(t)
  }

  /** Holds if `t` is a secret-bearing type in a file the policy covers. */
  predicate enforcedSecretType(TypeItem t) {
    secretType(t) and
    P::enforcedFile(fileOf(t))
  }

  /**
   * Holds if a field written as `tr` may hold secret material.
   */
  predicate fieldMayHoldSecret(FieldTypeRepr tr) {
    heldSecret(tr.getItem())
    or
    growableType(tr)
    or
    storageType(tr.getItem())
    or
    // Raw storage, an array of scalars at any depth. An array of a named type
    // is judged by its element, as a carrier.
    rawArray(tr)
  }

  /**
   * Holds if a field written as `tr` holds more than scalars.
   *
   * A carrier, a borrow or a workspace wrapper adds nothing of its own, so each
   * is judged by what it holds.
   */
  private predicate holdsMoreThanScalars(FieldTypeRepr tr) {
    tr.getItem() instanceof Builtins::ArrayType
    or
    tr.getItem() instanceof Builtins::SliceType
    or
    growableType(tr)
    or
    storageType(tr.getItem())
    or
    holdsMoreThanScalars([carried(tr, _), wrappedRepr(tr)])
    or
    not exists([carried(tr, _), wrappedRepr(tr)]) and
    not tr.getItem() instanceof ScalarItem and
    not holdsNothing(tr) and
    not isWorkspaceFile(fileOf(tr.getItem()))
  }

  /** Gets the type of a field of the workspace type that `tr` names. */
  private FieldTypeRepr wrappedRepr(FieldTypeRepr tr) {
    exists(TypeItem w | w = tr.getItem() and isWorkspaceFile(fileOf(w)) | result = fieldTypeRepr(w))
  }

  /** Holds if `tr` owns a scalar that nothing on the way to it erases. */
  private predicate ownsUnerasedScalar(FieldTypeRepr tr) {
    not tr.getItem() instanceof ZeroizingStruct and
    not wipesDirectly(tr.getItem()) and
    (
      tr.getItem() instanceof ScalarItem
      or
      ownsUnerasedScalar([carriedRepr(tr), wrappedRepr(tr)])
    )
  }

  /**
   * Holds if `t` holds scalars and nothing else.
   *
   * A scalar beside other storage is a flag or a length. Alone, it is what
   * makes `t` secret, such as a key kept in a `u128`.
   */
  predicate scalarsOnly(TypeItem t) {
    exists(fieldTypeRepr(t)) and
    not holdsMoreThanScalars(fieldTypeRepr(t))
  }

  /** Holds if `tr` is an array of scalars, at any depth. */
  private predicate rawArray(FieldTypeRepr tr) {
    tr.getItem() instanceof Builtins::ArrayType and
    (carriedRepr(tr).getItem() instanceof ScalarItem or rawArray(carriedRepr(tr)))
  }

  /**
   * Holds if a field written as `tr` keeps secret material nothing erases.
   *
   * The check is recursive. A field that neither erases itself nor sits inside
   * `Zeroizing` is cleared only when everything it is built from is. A field
   * with nothing to descend into has nowhere to delegate, so it stays reported.
   */
  predicate fieldNotWiped(FieldTypeRepr tr) {
    not tr.getItem() instanceof ZeroizingStruct and
    not wipesDirectly(tr.getItem()) and
    (
      fieldMayHoldSecret(tr) and
      (
        not exists(fieldTypeRepr(tr.getItem()))
        or
        storageType(tr.getItem()) and not leavesToElements(tr)
        or
        fieldNotWiped(fieldTypeRepr(tr.getItem()))
      )
      or
      // A carrier that does not erase, such as `Option` or a tuple, leaves
      // what it carries to erase itself.
      fieldNotWiped(carriedRepr(tr))
      or
      // A workspace wrapper holds what its own fields hold.
      exists(TypeItem w | w = tr.getItem() |
        isWorkspaceFile(fileOf(w)) and fieldNotWiped(fieldTypeRepr(w))
      )
    )
  }

  /**
   * Holds if `tr` is storage that no row names, which holds an element that
   * erases itself, or a workspace type that wraps such fields. What else it
   * carries is judged as a carrier's would be.
   */
  private predicate leavesToElements(FieldTypeRepr tr) {
    not storageRow(tr.getItem()) and
    exists(TypeItem e | e = carriedRepr(tr).getItem() | wipesItself(e) or wrapsWipers(e))
  }

  /** Holds if `t` erases itself on drop, or is `Zeroizing`. */
  private predicate wipesItself(TypeItem t) { t instanceof ZeroizingStruct or wipesDirectly(t) }

  /**
   * Holds if `w` is a workspace type with a field that erases itself, and
   * every other field does too, is a scalar, or wraps such fields in turn.
   */
  private predicate wrapsWipers(TypeItem w) { holdsWipingField(w) and not mayLeaveUnerased(w) }

  /** Holds if the workspace type `w` holds, at any depth, a wiping field. */
  private predicate holdsWipingField(TypeItem w) {
    isWorkspaceFile(fileOf(w)) and
    exists(TypeItem i | i = fieldTypeRepr(w).getItem() | wipesItself(i) or holdsWipingField(i))
  }

  /**
   * Holds if the workspace type `w` has a field that neither erases itself,
   * nor is a scalar, nor is a workspace type whose fields all do the same.
   */
  private predicate mayLeaveUnerased(TypeItem w) {
    isWorkspaceFile(fileOf(w)) and
    exists(FieldTypeRepr f | f = fieldTypeRepr(w) |
      not wipesItself(f.getItem()) and
      not f.getItem() instanceof ScalarItem and
      (
        not isWorkspaceFile(fileOf(f.getItem()))
        or
        not exists(fieldTypeRepr(f.getItem()))
        or
        mayLeaveUnerased(f.getItem())
      )
    )
  }

  /**
   * Holds if every field of `t` is erased or holds no secret, at any depth.
   *
   * Each field is checked alone, as one wrapped field says nothing about its
   * siblings.
   */
  predicate fieldsWipe(TypeItem t) {
    exists(fieldTypeRepr(t)) and
    not fieldNotWiped(fieldTypeRepr(t)) and
    not (scalarsOnly(t) and ownsUnerasedScalar(fieldTypeRepr(t)))
  }

  /**
   * Holds if something erases the secret material in `t`.
   *
   * Either `t` erases itself, or every secret-bearing field it holds is erased,
   * recursively. A type that is secret only for declaring `Zeroize` leaves the
   * erase to whoever holds it.
   */
  predicate zeroizeSatisfied(TypeItem t) {
    wipesDirectly(t)
    or
    fieldsWipe(t)
    or
    declaresErase(t) and not heldSecret(t)
  }

  /**
   * Holds if `e` reads byte storage rather than an opaque value.
   *
   * Fields are judged by their declared type, so a flag beside the bytes is not
   * mistaken for them. References and derefs are looked through.
   */
  predicate bytesExpr(Expr e) {
    e instanceof ArrayExpr
    or
    e.(MethodCallExpr).getIdentifier().getText() =
      ["as_bytes", "as_ref", "as_slice", "to_bytes", "into_bytes", "as_array", "expose_secret"]
    or
    exists(FieldTypeRepr tr | fieldMayHoldSecret(tr) |
      tr.spells(e.(FieldExpr).getStructField().getTypeRepr()) or
      tr.spells(e.(FieldExpr).getTupleField().getTypeRepr())
    )
    or
    bytesExpr(e.(RefExpr).getExpr())
    or
    bytesExpr(e.(PrefixExpr).getExpr())
  }

  /**
   * Holds if `f` compares byte storage with `how`, which stops early.
   *
   * `==` on bytes compiles to `memcmp`, which stops at the first mismatch. The
   * operand check keeps the rule on byte storage, so a flag or a length beside
   * the secret is not reported. `variableTimeSecretTest` judges secrecy.
   */
  predicate comparesBytes(Function f, string how) {
    exists(BinaryExpr be |
      be.getEnclosingCallable() = f and
      be.getOperatorName() = ["==", "!="] and
      bytesExpr([be.getLhs(), be.getRhs()]) and
      how = be.getOperatorName()
    )
  }

  /** Holds if nothing erases the secret material in `t`. */
  predicate unwipedSecret(TypeItem t) {
    enforcedSecretType(t) and
    not zeroizeSatisfied(t)
  }

  /**
   * Holds if the formatting and comparison rules cover `t`.
   *
   * A type that only offers `Zeroize`, such as a general algebra container,
   * holds public values as often as secret ones. One that erases on drop, or
   * holds a type that does, has said that what it holds is secret.
   */
  predicate comparedSecret(TypeItem t) {
    enforcedSecretType(t) and
    (
      heldSecret(t)
      or
      wipesSelf(t)
      or
      implementsTraitNamed(t, ["zeroize::ZeroizeOnDrop", "core::ops::drop::Drop"])
      or
      holdsWiper(t)
      or
      // Whatever the workspace keeps in `Zeroizing` is secret to it.
      keptInZeroizing(t)
    )
  }

  /** Holds if `t` holds, at any depth, a type that erases itself on drop. */
  private predicate holdsWiper(TypeItem t) {
    exists(TypeItem i | i = mentionedItem(fieldTypeRepr(t)) |
      i instanceof ZeroizingStruct or wipesDirectly(i) or holdsWiper(i)
    )
  }

  /**
   * Holds if a derived `Debug` over a field written as `tr` may print a secret.
   *
   * A field is cleared only when all it holds is known to redact. A type that
   * does not resolve, or a dependency's own, may print anything.
   */
  private predicate mayPrint(FieldTypeRepr tr) {
    not holdsNothing(tr) and
    (
      not exists(tr.getItem())
      or
      holdsElements(tr) and
      (
        not exists(carriedRepr(tr))
        or
        // Scalars in a row are storage, unlike one beside a secret.
        printsScalar(carriedRepr(tr)) and not holdsMoreThanScalars(carriedRepr(tr))
      )
      or
      (holdsElements(tr) or printsArguments(tr.getItem())) and
      (mayPrint(carried(tr, _)) or missesArgument(tr))
      or
      exists(TypeItem i | i = tr.getItem() |
        isWorkspaceFile(fileOf(i)) and
        (
          debugReads(i, any(FieldTypeRepr read | mayPrint(read)))
          or
          reachesPastFields(i)
          or
          heldSecret(i) and printsOnlyScalars(i)
        )
        or
        not isWorkspaceFile(fileOf(i)) and
        not i instanceof ScalarItem and
        not holdsElements(tr) and
        not printsArguments(i)
      )
    )
  }

  /** Holds if `tr` is a container whose `Debug` prints each element. */
  private predicate holdsElements(FieldTypeRepr tr) {
    tr.getItem() instanceof Builtins::ArrayType or
    tr.getItem() instanceof Builtins::SliceType or
    growableType(tr)
  }

  /** Holds if an argument of `tr` does not resolve, as one a macro writes. */
  private predicate missesArgument(FieldTypeRepr tr) {
    count(tr.getAnArgument()) <
      count(int i | exists(tr.getItem().getGenericParamList().getTypeParam(i)))
  }

  /** Holds if the `Debug` of `i` prints its arguments and nothing more. */
  private predicate printsArguments(TypeItem i) {
    i instanceof Builtins::TupleType or
    i instanceof Builtins::RefSharedType or
    i instanceof Builtins::RefMutType or
    i instanceof OptionEnum or
    i instanceof ResultEnum or
    i instanceof ZeroizingStruct or
    i.(Addressable).getCanonicalPath() = ["alloc::boxed::Box", "alloc::rc::Rc", "alloc::sync::Arc"]
  }

  /**
   * Holds if the `Debug` of `i` may print a field written as `tr`.
   *
   * Any field may be, unless an impl written by hand does nothing with `self`
   * but name fields, and not that one.
   */
  private predicate debugReads(TypeItem i, FieldTypeRepr tr) {
    tr = fieldTypeRepr(i) and
    not exists(Function fmt | namesFieldsOnly(i, fmt) |
      not exists(FieldExpr fe | enclosingFunction(fe) = fmt |
        tr.spells([fe.getStructField().getTypeRepr(), fe.getTupleField().getTypeRepr()])
      )
    )
  }

  /** Holds if `fmt`, the `Debug` of `i`, uses `self` only to name fields. */
  private predicate namesFieldsOnly(TypeItem i, Function fmt) {
    fmt = methodOf(i, "core::fmt::Debug", "fmt") and
    count(methodOf(i, "core::fmt::Debug", "fmt")) = 1 and
    not hasDerivedImpl(i, "core::fmt::Debug") and
    forall(VariableAccess self |
      self.getVariable().getSelfParam() = fmt.getSelfParam() and enclosingFunction(self) = fmt
    |
      exists(FieldExpr fe | fe.getContainer() = self |
        handedToFormat(fe)
        or
        exists(FieldTypeRepr tr | tr.getItem() instanceof ScalarItem |
          tr.spells([fe.getStructField().getTypeRepr(), fe.getTupleField().getTypeRepr()])
        )
      )
    )
  }

  /**
   * Holds if the `Debug` of `i`, written by hand, may print what its fields
   * would redact, as when it calls a getter or lends them to a helper.
   */
  private predicate reachesPastFields(TypeItem i) {
    exists(methodOf(i, "core::fmt::Debug", "fmt")) and
    not hasDerivedImpl(i, "core::fmt::Debug") and
    not namesFieldsOnly(i, _) and
    exists(FieldTypeRepr tr | tr = fieldTypeRepr(i) |
      not holdsNothing(tr) and not tr.getItem() instanceof ScalarItem
    )
  }

  /** Holds if `fe` is printed as it is, by the `Debug` of its own type. */
  private predicate handedToFormat(FieldExpr fe) {
    exists(Expr arg | arg = fe or arg.(RefExpr).getExpr() = fe |
      arg = any(FormatArgsArg a).getExpr()
      or
      exists(MethodCallExpr mc | arg = mc.getArgList().getAnArg() |
        mc.getIdentifier().getText() = ["field", "entry", "key", "value"]
      )
    )
  }

  /** Holds if `i` is an enum with no fields, which prints as its variant. */
  private predicate isBareEnum(TypeItem i) {
    i instanceof Enum and isWorkspaceFile(fileOf(i)) and not exists(writtenFieldType(i))
  }

  /** Holds if a `Debug` over a field written as `tr` prints a scalar. */
  private predicate printsScalar(FieldTypeRepr tr) {
    tr.getItem() instanceof ScalarItem
    or
    isBareEnum(tr.getItem())
    or
    printsScalar(carried(tr, _))
    or
    exists(TypeItem i | i = tr.getItem() and isWorkspaceFile(fileOf(i)) |
      debugReads(i, any(FieldTypeRepr read | printsScalar(read)))
    )
  }

  /** Holds if `t` holds only scalars, and its `Debug` prints one. */
  private predicate printsOnlyScalars(TypeItem t) {
    scalarsOnly(t) and debugReads(t, any(FieldTypeRepr read | printsScalar(read)))
  }

  /** Holds if `t` can be formatted without redacting its contents. */
  predicate unredactedSecret(TypeItem t, string cause) {
    comparedSecret(t) and
    (
      derivesTrait(t, "core::fmt::Debug") and
      (mayPrint(fieldTypeRepr(t)) or printsOnlyScalars(t) or isBareEnum(t)) and
      cause = "derives Debug"
      or
      derivesTrait(t, "core::fmt::Display") and cause = "derives Display"
      or
      not surelyHasTrait(t, "core::fmt::Debug") and cause = "has no manual Debug"
    )
  }

  /**
   * Holds if `f` erases internally but hands the caller a bare `retType`.
   *
   * Erasing that copy is left to the caller. A `Zeroizing<..>` return is the
   * wanted shape and a reference borrows, so neither is reported.
   */
  predicate leakedWipedBytes(Function f, string retType) {
    P::enforcedFile(fileOf(f)) and
    not isTestCode(f) and
    wipesInBody(f) and
    byteContainer(f.getRetType().getTypeRepr(), retType)
  }

  /** Holds if `t` can be compared in a time that depends on its contents. */
  predicate variableTimeSecretEq(TypeItem t) {
    comparedSecret(t) and
    hasTrait(t, "core::cmp::PartialEq") and
    mayCompareInVariableTime(t)
  }

  /** Holds if `t` can be ordered in a time that depends on its contents. */
  predicate variableTimeSecretOrd(TypeItem t) {
    comparedSecret(t) and
    mayOrderInVariableTime(t)
  }

  /**
   * Holds if `f`, a method of a secret type, answers a yes/no question about its
   * own bytes in variable time, using `how`.
   *
   * The `eq` of `PartialEq` has its own rule. This covers predicates beside it,
   * such as an `is_null` that returns at the first non-zero byte and so leaks
   * the length of the leading run of zeroes.
   */
  predicate variableTimeSecretTest(Function f, string how) {
    exists(TypeItem t, Impl i |
      enforcedSecretType(t) and
      i.getSelf() = t and
      f = implItem(i) and
      not isTestCode(f) and
      not f = methodOf(t, "core::cmp::PartialEq", "eq") and
      namedTypeItem(f.getRetType().getTypeRepr()) instanceof Builtins::Bool and
      (
        stopsEarly(f, how)
        or
        comparesBytes(f, how)
      )
    )
  }

  /**
   * Holds if what the rule `rule` reports at `l` is ignored.
   *
   * Either `l` is the item, or it sits in the function, that an `ignoreLeak`
   * row for that rule, or for every rule, names.
   */
  bindingset[rule]
  predicate ignoreLeakAt(Locatable l, string rule) {
    exists(IgnoreLeakPath p | ignoreLeak(p, ["", rule]) |
      exists(Function f | f = l or f = enclosingFunction(l) | f = itemOf(p))
      or
      l.(TypeItem) = itemOf(p)
    )
  }

  /** Holds if `f` is covered by the rules over locals. */
  private predicate localScope(Function f) {
    P::enforcedFile(fileOf(f)) and
    not isTestCode(f)
  }

  /**
   * Holds if `p` binds a local the rules cover, by `let`, `if let`, a `match`
   * arm or a closure parameter.
   *
   * A function parameter holds the caller's copy, which the caller's own
   * binding answers for.
   */
  predicate coveredLocal(IdentPat p) {
    p = any(Variable v).getPat() and
    not p.isRef() and
    not p = any(Function f).getParamList().getAParam().getPat() and
    not derivedFunction(enclosingFunction(p)) and
    not boundThroughBorrow(p) and
    localScope(enclosingFunction(p))
  }

  /**
   * Holds if `va` builds a value of a workspace type that erases itself.
   *
   * It is built as `Self(va)`, `Name(va)` or `Self { field: va }`, which makes
   * that type its keeper.
   */
  private predicate handedToWiper(VariableAccess va) {
    zeroizeSatisfied(constructedWith(va))
    or
    exists(CallExpr c | va = c.getArgList().getAnArg() and zeroizingNew(calledPath(c)))
  }

  /**
   * Holds if the local bound by `p` stays behind where it was declared.
   *
   * It is neither erased, returned nor handed to a type that erases, and is
   * never moved out or is `Copy`, so a move leaves the original in place. A
   * `Copy` local handed to a type that erases passes a copy, so it too stays.
   */
  predicate keptLocal(Pat p) {
    (
      copyTyped(p)
      or
      not (movedOut(p) or optionTaken(p))
    ) and
    not wipedLocal(p) and
    not payloadWipe(p, _) and
    not returnedLocal(p) and
    not returnedToWiper(p) and
    not (handedToWiper(accessOf(p)) and not copyTyped(p))
  }

  /**
   * Holds if the `Option` that `p` binds hands its payload on: by a method that
   * takes it, by `?`, or to what a pattern or another local binds.
   */
  private predicate optionTaken(Pat p) {
    inferredItem(p) instanceof OptionEnum and
    exists(Expr read | read = accessOf(p) |
      exists(MethodCallExpr mc, SelfParam sp |
        read = mc.getReceiver() and sp = mc.getStaticTarget().getSelfParam()
      |
        not sp.isRef() or mc.getIdentifier().getText() = "take"
      )
      or
      read = any(TryExpr t).getExpr()
      or
      exists(Pat whole, IdentPat part | takesApart(whole, read) and whole = part.getParentNode*() |
        // A part that is `Copy` leaves the rest where it was.
        not part.isRef() and not copyTyped(part) and not scalarTyped(part)
      )
    )
  }

  /**
   * Holds if the callable binding the local `p` binds returns it in a type
   * that erases it, bare or in a wrapper, as in `Some(Sealed(copy))`.
   */
  private predicate returnedToWiper(Pat p) {
    exists(VariableAccess va, Expr built | va = accessOf(p) and va = builtPart(built) |
      handedBack(p.getEnclosingCallable(), built) and
      zeroizeSatisfied(constructedWith(va))
    )
  }

  /**
   * Gets a path into the type of `p` that only carriers lie above: an `Option`,
   * a tuple, or a `Result` inside one.
   */
  private TI::TypePath heldPath(Pat p) {
    p = any(Variable v).getPat() and result.isEmpty()
    or
    exists(TI::TypePath outer, T::Type t |
      outer = heldPath(p) and
      t = TI::inferType(p, outer) and
      result = outer.append(TI::TypePath::singleton(t.getPositionalTypeParameter(_)))
    |
      t instanceof T::TupleType
      or
      t.(T::DataType).getTypeItem() instanceof OptionEnum
      or
      not outer.isEmpty() and t.(T::DataType).getTypeItem() instanceof ResultEnum
    )
  }

  /** Holds if `i` is a dependency type that owns storage nothing erases. */
  private predicate unerasedItem(TypeItem i) {
    not isWorkspaceFile(fileOf(i)) and
    not wipesDirectly(i) and
    not i instanceof ZeroizingStruct and
    not i instanceof OptionEnum and
    not i instanceof ResultEnum and
    not i instanceof ScalarItem and
    not i instanceof Builtins::TupleType
  }

  /** Holds if what `p` holds at `path` is built from a type that erases. */
  private predicate erasesWithin(Pat p, TI::TypePath path) {
    path = heldPath(p) and
    exists(TI::TypePath below, TypeItem i |
      i = TI::inferType(p, below).(T::DataType).getTypeItem() and
      path.isPrefixOf(below) and
      (i instanceof ZeroizingStruct or wipesDirectly(i))
    )
  }

  /**
   * Holds if the local bound by `p` owns storage that nothing erases.
   *
   * A carrier erases nothing itself and answers for each part of what it
   * holds. A part that inference gives no type may be anything.
   */
  predicate neverWipes(Pat p) {
    not borrowTyped(p) and unerasedItem(inferredItem(p))
    or
    exists(TI::TypePath path | path = heldPath(p) and not path.isEmpty() |
      not exists(TI::inferType(p, path))
      or
      exists(T::Type t | t = TI::inferType(p, path) and not erasesWithin(p, path) |
        unerasedItem(t.(T::DataType).getTypeItem()) and
        not t instanceof T::RefType and
        not t instanceof T::PtrType
        or
        not t instanceof T::DataType
      )
    )
  }

  /**
   * Holds if `p` binds a dependency's secret key and leaves it behind unerased.
   *
   * The key comes from the dependency's constructors and the workspace's RNG,
   * not from a field of a workspace type, so its type marks it as secret.
   */
  predicate keptDependencySecret(IdentPat p) {
    coveredLocal(p) and
    exists(TypeItem t | t = inferredItem(p) |
      not isWorkspaceFile(fileOf(t)) and
      P::declaredSecret(t) and
      not wipesDirectly(t)
    ) and
    keptLocal(p) and
    neverWipes(p)
  }

  /**
   * Holds if `p` binds a local erased by hand, which the path `t` skips.
   *
   * The local owns storage with no erasing `Drop`. The hand erase marks it as
   * secret, and `t` is a `?` that leaves the function before that erase.
   */
  predicate skippedWipe(IdentPat p, TryExpr t) {
    coveredLocal(p) and
    neverWipes(p) and
    skipsWipe(p, t)
  }
}
