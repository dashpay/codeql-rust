/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Follows secret material into storage that nothing erases. It
 *              starts from what is secret by type and from what the code wraps
 *              in `Zeroizing` or erases by hand.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.filters
import dashpay.rust.common.paths
import dashpay.rust.common.places
import dashpay.rust.common.secret
import dashpay.rust.common.secret.subtle
import dashpay.rust.common.secret.zeroize
import dashpay.rust.common.traits
import dashpay.rust.common.types
import rust
import codeql.rust.dataflow.DataFlow
import codeql.rust.dataflow.TaintTracking
private import codeql.rust.controlflow.ControlFlowGraph
private import codeql.rust.frameworks.stdlib.Builtins as Builtins
private import codeql.rust.frameworks.stdlib.Stdlib
private import codeql.rust.internal.PathResolution

/**
 * Holds if the local `local` of the function at `path` is ignored as a sink.
 *
 * The local was audited by hand to stage its secret safely, and naming it
 * keeps the rest of the function under the rules. Rows live in
 * `defaults.model.yml`.
 */
extensible private predicate ignoreSinks(string path, string local);

/** A path an `ignoreSinks` row names. */
private class IgnoreSinkPath extends FunctionPath {
  IgnoreSinkPath() { ignoreSinks(this, _) }
}

/** Holds if the `ignoreSinks` row `path`, `local` names no local there. */
predicate strayLocalRow(string path, string local) {
  exists(IgnoreSinkPath p, Function f | p = path and f = itemOf(p) |
    ignoreSinks(p, local) and
    workspaceRow(p) and
    not exists(Variable v | v.getText() = local and enclosingFunction(v.getPat()) = f)
  )
}

/**
 * Holds if the type at `path` is not treated as secret.
 *
 * A workspace type is no flow source, as it carries public ids and tweaks as
 * often as secrets. A dependency type stops the flow, as it carries only
 * public material. Rows live in `defaults.model.yml`.
 */
extensible private predicate ignoreTypes(string path);

/** A path an `ignoreTypes` row names. */
private class IgnoredType extends TypePath {
  IgnoredType() { ignoreTypes(this) }
}

/**
 * Holds if the parameters and locals named `name` in the function, module or
 * crate at `path` carry a secret, whatever their type.
 *
 * The flow starts from every read of one. Rows live in `defaults.model.yml`.
 */
extensible private predicate secretParameters(string path, string name);

/** A path a `secretParameters` row names. */
private class SecretParameterPath extends ScopePath {
  SecretParameterPath() { secretParameters(this, _) }
}

/** Holds if the `secretParameters` row `path`, `name` names no variable. */
predicate strayVariableRow(string path, string name) {
  exists(SecretParameterPath p | p = path and exists(itemWithin(p)) |
    secretParameters(p, name) and
    workspaceRow(p) and
    not exists(Variable v | v.getText() = name and enclosingFunction(v.getPat()) = itemWithin(p))
  )
}

/** Holds if `v` is a variable that a `secretParameters` row names. */
private predicate namedSecret(Variable v) {
  exists(SecretParameterPath p |
    secretParameters(p, v.getText()) and
    enclosingFunction(v.getPat()) = itemWithin(p)
  )
}

/**
 * Holds if what `path` names must decide no branch, loop bound, index or
 * division on a secret: a function, the methods of a type, or the functions
 * of a module or a crate, and the workspace functions those call.
 *
 * Rows live in `defaults.model.yml`.
 */
extensible private predicate constantTimeTargets(string path);

/** A path a `constantTimeTargets` row names. */
private class ConstantTimeTargetPath extends ScopePath {
  ConstantTimeTargetPath() { constantTimeTargets(this) }
}

/**
 * Holds if the function at `path` returns a secret. A type whose values are
 * secret takes a `secretTypes` row. Rows live in `defaults.model.yml`.
 */
extensible private predicate secretValues(string path);

/** A path a `secretValues` row names. */
private class SecretValuePath extends ItemPath {
  SecretValuePath() { secretValues(this) }
}

/**
 * Holds if the `secretValues` row `path` names an item, but no function. A
 * type named there marks nothing secret.
 */
predicate strayValueRow(string path) {
  exists(SecretValuePath p | p = path | exists(itemOf(p)) and not itemOf(p) instanceof Function)
}

/**
 * Holds if `e` is a value of a type, or a borrow of one, that a `secretTypes`
 * row names, or the result of a call that a `secretValues` row names.
 */
private predicate modeledSecret(Expr e) { secretTyped(e) or secretValue(e) }

/**
 * Holds if `e` is a value of a type, or a borrow of one, that a `secretTypes`
 * row names.
 *
 * The impls of a named type build its values from nothing secret, but what
 * they are handed is as secret as anywhere else. A derived erase only writes.
 */
private predicate secretTyped(Expr e) {
  exists(TypeItem t | t = borrowedItem(e) |
    isSecretType(t) and
    not derivedErase(enclosingFunction(e)) and
    (
      not enclosingFunction(e) = implItem(any(Impl i | i.getSelf() = t))
      or
      handedIn(e)
    )
  )
}

/**
 * Holds if `e` calls a function, or an impl of a trait function, that a
 * `secretValues` row names.
 */
private predicate secretValue(Call e) {
  exists(Function f, Function g | f = e.getStaticTarget() and g = itemOf(any(SecretValuePath p)) |
    f = g or f.implements(g)
  )
}

/** Holds if `f` is in a `Zeroize` or `Drop` impl that a derive writes. */
private predicate derivedErase(Function f) {
  exists(Impl i | f = implItem(i) |
    i = any(TypeItem t).getADeriveMacroExpansion().getItem(_) and
    i.getTrait().getCanonicalPath() = ["zeroize::Zeroize", "core::ops::drop::Drop"]
  )
}

/** Holds if `e` reads `self` or a parameter of the function it is in. */
private predicate handedIn(VariableAccess e) {
  exists(Function f, Variable v | f = enclosingFunction(e) and v = e.getVariable() |
    v.getSelfParam() = f.getSelfParam() or
    v.getPat() = f.getParamList().getAParam().getPat()
  )
}

/** Secret flow sources, sinks, barriers and steps under the policy `P`. */
module SecretFlow<SecretPolicySig P> {
  private module S = Secret<P>;

  /**
   * Holds if the unit holding `f` defines a secret type, holds a variable, a
   * call or a value that a row says is secret, or erases something by hand.
   *
   * A crate that keeps its secrets in plain arrays declares no secret type.
   */
  private predicate holdsSecrets(File f) {
    exists(File g | P::unitOf(g) = P::unitOf(f) |
      exists(TypeItem t | S::enforcedSecretType(t) and g = fileOf(t))
      or
      exists(Variable v | namedSecret(v) and not isTestCode(v.getPat()) and g = fileOf(v.getPat()))
      or
      exists(Expr e | modeledSecret(e) and g = fileOf(e))
      or
      exists(Pat p | erasedByHand(p) and g = fileOf(p))
      or
      exists(Expr e |
        (e = erasedBy(_) or placeErasedWhole(e)) and
        not scalarTyped(e) and
        g = fileOf(e)
      )
    )
  }

  /** Holds if `f` is covered by the secret flow rules. */
  private predicate flowScope(Function f) {
    P::enforcedFile(fileOf(f)) and
    holdsSecrets(fileOf(f)) and
    not isTestCode(f)
  }

  /**
   * Holds if `f` is covered by the constant-time rule.
   *
   * A crate that keeps its secrets in plain slices declares no secret type,
   * so the rows that name its secrets decide what flows, not its types.
   */
  private predicate controlScope(Function f) {
    P::enforcedFile(fileOf(f)) and
    not isTestCode(f)
  }

  /** Holds if `v` is a local that an `ignoreSinks` row names. */
  private predicate auditedLocal(Variable v) {
    exists(IgnoreSinkPath p |
      enclosingFunction(v.getPat()) = itemOf(p) and
      ignoreSinks(p, v.getText())
    )
  }

  /**
   * Holds if `e` fills or reads an audited local, at its `let` initializer, by
   * access or by a copy taken out of it.
   */
  private predicate auditedSink(Expr e) {
    exists(Variable v | auditedLocal(v) |
      e = any(LetStmt s | s.getPat() = v.getPat()).getInitializer()
      or
      placeRoot([e, e.(PrefixExpr).getExpr()]) = v.getAnAccess()
    )
  }

  /** Holds if `va` reads a variable that a `secretParameters` row names. */
  private predicate secretVariable(VariableAccess va) {
    namedSecret(va.getVariable()) and flowScope(enclosingFunction(va))
  }

  /** Holds if `va` reads a variable that a `secretParameters` row names. */
  private predicate secretParameter(VariableAccess va) {
    controlScope(enclosingFunction(va)) and namedSecret(va.getVariable())
  }

  /**
   * Holds if `e` reads secret storage.
   *
   * This is a field of a type that is secret by name, other than a scalar flag
   * riding along with the bytes. A type that only erases, like a scratch
   * buffer, stages public data too and is no source.
   */
  private predicate secretRead(Expr e) {
    exists(FieldExpr fe, TypeRepr fr, TypeItem t |
      fe = e and
      t = fieldOwner(fe, fr) and
      S::secretType(t) and
      P::declaredSecret(t) and
      not t = itemOf(any(IgnoredType p)) and
      not scalarRepr(fr) and
      not isTestCode(fe)
    )
  }

  /**
   * Holds if `e` reads a field of a type that the comparison rules cover but
   * no row names, as it erases itself on drop or holds a secret.
   */
  private predicate comparedRead(Expr e) {
    exists(FieldExpr fe, TypeRepr fr, TypeItem t |
      fe = e and
      t = fieldOwner(fe, fr) and
      S::comparedSecret(t) and
      not P::declaredSecret(t) and
      not t = itemOf(any(IgnoredType p)) and
      not scalarRepr(fr) and
      not isTestCode(fe)
    )
  }

  /** Gets `e` without the borrows, derefs, indexes and parentheses on it. */
  private Expr placeOf(Expr e) {
    result = e and
    not e instanceof RefExpr and
    not e instanceof DerefExpr and
    not e instanceof ParenExpr and
    not e instanceof IndexExpr
    or
    result =
      placeOf([
          e.(RefExpr).getExpr(), e.(DerefExpr).getExpr(), e.(ParenExpr).getExpr(),
          e.(IndexExpr).getBase()
        ])
  }

  /** Gets what `e` lends mutably, by `&mut`, `as_mut` or the like. */
  private Expr mutablyLent(Expr e) {
    e.(RefExpr).isMut() and result = e.(RefExpr).getExpr()
    or
    e.(MethodCallExpr).getIdentifier().getText() = ["as_mut", "as_deref_mut", "iter_mut"] and
    result = e.(MethodCallExpr).getReceiver()
  }

  /**
   * Holds if `e` names a place the code erases by hand: by an erase, a step
   * that erases it whole, or a pattern that lends its payload to either.
   */
  private predicate erasedTarget(Expr e) {
    e = placeOf(erasedBy(_))
    or
    exists(Expr whole | placeErasedWhole(whole) and e = placeOf(whole))
    or
    // `if let Some(b) = held.as_mut() { b.zeroize() }` erases `held` in place.
    exists(IdentPat part, Pat whole, Expr lent |
      erasedTarget(accessOf(part)) and
      part.getParentNode+() = whole and
      e = placeOf(mutablyLent(lent))
    |
      whole = any(LetExpr l | l.getScrutinee() = lent).getPat() or
      whole = any(MatchExpr m | m.getScrutinee() = lent).getMatchArmList().getAnArm().getPat()
    )
    or
    exists(Expr via | erasedTarget(via) and e = lentPlace(via))
  }

  /**
   * Gets the place `e` lends mutably: by `&mut` or `as_mut`, then `unwrap`,
   * or through a local that is never rebound and holds such a borrow.
   */
  private Expr lentPlace(Expr e) {
    result = placeOf(mutablyLent(e))
    or
    e.(MethodCallExpr).getIdentifier().getText() = ["unwrap", "expect"] and
    result = lentPlace(e.(MethodCallExpr).getReceiver())
    or
    exists(Variable v, LetStmt s |
      e = v.getAnAccess() and
      s.getPat() = v.getPat() and
      not v.isMutable() and
      result = lentPlace(s.getInitializer())
    )
  }

  /** Holds if `e` names a place the code erases by hand, or one holding it. */
  private predicate erasedPath(Expr e) {
    erasedTarget(e)
    or
    erasedPath(any(FieldExpr fe | e = fe.getContainer()))
  }

  /** Holds if `a` names the same place as `b`, which is erased or holds one. */
  private predicate samePlace(Expr a, Expr b) {
    erasedPath(b) and
    (
      a.(VariableAccess).getVariable() = b.(VariableAccess).getVariable()
      or
      exists(FieldExpr fa, FieldExpr fb | fa = a and fb = b |
        samePlace(fa.getContainer(), fb.getContainer()) and
        (
          fa.getStructField() = fb.getStructField() or
          fa.getTupleField() = fb.getTupleField()
        )
      )
    )
  }

  /**
   * Holds if `n` reads a place the code erases by hand, such as a local,
   * `self`, a field, or what holds a payload erased in place.
   */
  private predicate erasedPlace(DataFlow::Node n) {
    exists(Expr e, Expr target | e = n.asExpr() |
      erasedTarget(target) and
      samePlace(e, target) and
      not scalarTyped(e)
    )
  }

  /** Holds if `f` erases something by hand. */
  private predicate erasesByHand(Function f) {
    exists(Expr e |
      (e = erasedBy(_) or placeErasedWhole(e)) and
      not scalarTyped(e) and
      enclosingFunction(e) = f
    )
    or
    exists(Pat p | erasedByHand(p) and enclosingFunction(p) = f)
  }

  /**
   * Holds if `p` binds secret storage that a pattern takes out of a value, as
   * `let Key(bytes) = key` or `let Named { bytes, .. } = named` do, or a part
   * of it a tuple pattern within takes.
   */
  private predicate secretBinding(IdentPat p) {
    exists(Pat field, TypeRepr fr, TypeItem t |
      boundField(field, fr) and
      fr = writtenFieldType(t) and
      S::secretType(t) and
      P::declaredSecret(t) and
      not t = itemOf(any(IgnoredType i)) and
      not scalarRepr(fr) and
      not isTestCode(p)
    |
      p = field
      or
      p = tuplePart(field) and not scalarTyped(p)
    )
  }

  /** Gets a part of what `pat` binds that tuple patterns within it take. */
  private Pat tuplePart(Pat pat) { result = [pat, tuplePart(pat)].(TuplePat).getAField() }

  /** Holds if the pattern `field` takes the field written as `fr`. */
  private predicate boundField(Pat field, TypeRepr fr) {
    exists(TupleStructPat tp, int i | field = tp.getField(i) |
      fr = tp.getTupleField(i).getTypeRepr()
    )
    or
    exists(StructPat sp, StructPatField f |
      f = sp.getStructPatFieldList().getAField() and field = f.getPat()
    |
      fr = sp.getStructField(f.getFieldName()).getTypeRepr()
    )
  }

  /**
   * Holds if `e` converts secret material into a non-secret workspace type or a
   * scalar, which the type system declares public.
   */
  private predicate declassified(Expr e) { scalarTyped(e) or publicTyped(e) }

  /**
   * Holds if `e` is of a workspace type that neither holds a secret nor erases,
   * or of a dependency type that an `ignoreTypes` row names.
   */
  private predicate publicTyped(Expr e) {
    exists(TypeItem t | t = inferredItem(e) |
      isWorkspaceFile(fileOf(t)) and
      not S::secretType(t) and
      not isSecretType(t) and
      not wipesDirectly(t)
      or
      not isWorkspaceFile(fileOf(t)) and
      t = itemOf(any(IgnoredType p))
    )
  }

  /** Gets the tuple that `e` builds, in any nesting of `Ok` and `Some`. */
  private TupleExpr builtTuple(Expr e) {
    result = e
    or
    e.(TupleVariantExpr).getVariant() = [any(OptionEnum o).getSome(), any(ResultEnum r).getOk()] and
    result = builtTuple(e.(CallExpr).getArgList().getArg(0))
  }

  /** Holds if `e` is what `f` returns as bare bytes. */
  private predicate bareReturnSink(Expr e, Function f) {
    flowScope(f) and
    bareCarrier(f.getRetType().getTypeRepr()) and
    exists(Expr returned | returnsExpr(f, returned) |
      e = returned and not exists(builtTuple(returned))
      or
      // Only the fields that are bare, not a wrapped one beside them.
      exists(int i | e = builtTuple(returned).getField(i) |
        bareField(f.getRetType().getTypeRepr(), i)
      )
    )
  }

  /**
   * Holds if `e` fills the local `p` binds, at its `let` initializer or through
   * an access, and that local stays put and is never erased.
   */
  private predicate bareLocalSink(Expr e, IdentPat p) {
    S::coveredLocal(p) and
    flowScope(enclosingFunction(p)) and
    e = [any(LetStmt s | s.getPat() = p).getInitializer(), accessOf(p).(Expr)] and
    S::keptLocal(p) and
    S::neverWipes(p)
  }

  /** Gets `e` or a parenthesised expression around it. */
  private Expr parenthesised(Expr e) {
    result = e
    or
    result.(ParenExpr).getExpr() = parenthesised(e)
  }

  /**
   * Holds if `c` hands its argument to a non-`Copy` secret type of the
   * workspace, which takes the array as its own storage and erases it.
   */
  private predicate intoOwnedSecret(Call c) {
    exists(Function f, Impl i, TypeItem t |
      f = c.getStaticTarget() and
      f = implItem(i) and
      i.getSelf() = t and
      S::secretType(t) and
      not hasTrait(t, "core::marker::Copy")
    )
  }

  /** Holds if `mc` takes its receiver by value. */
  private predicate byValueReceiver(MethodCallExpr mc) {
    exists(SelfParam sp | sp = mc.getStaticTarget().getParamList().getSelfParam() | not sp.isRef())
  }

  /**
   * Holds if `e` copies a value out of a `Zeroizing` into a temporary that
   * nothing erases.
   *
   * Nothing moves out of a `Deref`, so any use of `e` by value is a copy. It
   * is an argument to a call whose callee cannot answer for it, the receiver
   * of a method that consumes it, or an operand of an operator.
   */
  private predicate copiedOutOfWiper(DerefExpr e) {
    inferredItem(e.getExpr()) instanceof ZeroizingStruct and
    flowScope(enclosingFunction(e)) and
    not scalarTyped(e) and
    exists(Expr v | v = parenthesised(e) |
      exists(Call c | v = c.getAPositionalArgument() | not intoOwnedSecret(c))
      or
      exists(MethodCallExpr mc | v = mc.getReceiver() | byValueReceiver(mc))
      or
      // `current + *scalar` copies the scalar onto the stack, where a borrow,
      // `&*scalar`, reads it in place.
      copyTyped(e) and
      not arrayTyped(e) and
      exists(BinaryExpr be | v = [be.getLhs(), be.getRhs()])
    )
  }

  /**
   * Holds if `e` is byte storage compared with `==` or `!=`.
   *
   * That compiles to `memcmp`, which stops at the first mismatch.
   */
  private predicate comparedInVariableTime(Expr e) {
    exists(EqualityOperation be |
      e = [be.getLhs(), be.getRhs()] and
      (arrayTyped(e) or S::bytesExpr(e) or e instanceof IndexExpr) and
      flowScope(enclosingFunction(be))
    )
  }

  /**
   * Holds if `e` is searched by an adapter that stops at the first item that
   * settles it, such as `all` or `contains`, or is what a search looks for.
   */
  private predicate searchedInVariableTime(Expr e) {
    exists(MethodCallExpr mc | shortCircuits(mc) |
      e = mc.getReceiver()
      or
      mc.getIdentifier().getText() = search() and e = mc.getArgList().getAnArg()
    ) and
    flowScope(enclosingFunction(e))
  }

  /** Holds if `c` is a field of a tuple, struct or variant, or an element. */
  private predicate builtContent(DataFlow::ContentSet c) {
    exists(DataFlow::Content k | k = c.getAReadContent() |
      k instanceof DataFlow::FieldContent or k instanceof DataFlow::ElementContent
    )
  }

  /**
   * Holds if a secret in `a` is in `b` too: through a borrow, a `?`, a
   * dereference, a view, a field or an opaque call. Taint tracking reads
   * elements on its own.
   */
  private predicate secretStep(DataFlow::Node a, DataFlow::Node b) {
    b.asExpr().(RefExpr).getExpr() = a.asExpr()
    or
    // `?` hands on the value it unwraps, however the carrier was tainted.
    b.asExpr().(TryExpr).getExpr() = a.asExpr()
    or
    // A dereference copies what the borrow points at, `*tweak`.
    b.asExpr().(DerefExpr).getExpr() = a.asExpr()
    or
    // A view of or copy taken from a secret value is the value.
    exists(MethodCallExpr mc |
      mc.getReceiver() = a.asExpr() and
      b.asExpr() = mc and
      mc.getIdentifier().getText() =
        [
          "as_bytes", "as_ref", "as_mut", "as_slice", "as_array", "to_bytes", "into_bytes",
          "to_vec", "clone", "expose_secret"
        ]
    )
    or
    // A field of a secret value is secret.
    b.asExpr().(FieldExpr).getContainer() = a.asExpr()
    or
    // A dependency may write what it computes into a place it was lent,
    // which holds it from the call on.
    exists(Call call | opaqueStepVia(call, a.asExpr(), b.asExpr()) |
      b.asExpr() = call or
      b.asExpr().getParentNode+() = call or
      readAfterLending(call, b.asExpr())
    )
  }

  /**
   * Holds if `c` is a qualified call that inference cannot resolve.
   *
   * From a value as common as one in `Zeroizing`, it fans out through every
   * impl of a trait, into code that never touches it.
   */
  private predicate unresolvedQualifiedCall(CallExpr c) {
    not exists(c.(Call).getStaticTarget()) and
    exists(pathQualifierName(calledPath(c)))
  }

  private newtype TSourceKind =
    TStored() or
    TDeclared() or
    TCompared() or
    TScalar()

  /**
   * The kind of a flow source: storage that a type or a row says is secret,
   * a value the code wraps in `Zeroizing` or erases by hand, storage that
   * only the comparison rules take for secret, or an item read out of any.
   */
  class SourceKind extends TSourceKind {
    /** Gets a textual representation of this kind. */
    string toString() {
      this = TStored() and result = "stored"
      or
      this = TDeclared() and result = "declared"
      or
      this = TCompared() and result = "compared"
      or
      this = TScalar() and result = "scalar"
    }
  }

  /**
   * Tracks secret storage, and what the code declares secret by wrapping it
   * in `Zeroizing` or erasing it by hand, into places that do not erase it.
   *
   * A declared secret is not followed to the result of a qualified call that
   * inference cannot resolve.
   */
  module SecretFlowConfig implements DataFlow::StateConfigSig {
    class FlowState = SourceKind;

    predicate isSource(DataFlow::Node n, FlowState kind) {
      kind = TStored() and
      (
        secretRead(n.asExpr())
        or
        secretBinding(n.asPat())
        or
        secretVariable(n.asExpr())
        or
        modeledSecret(n.asExpr()) and flowScope(enclosingFunction(n.asExpr()))
      )
      or
      kind = TDeclared() and
      (zeroizingTyped(n.asExpr()) or erasedByHand(n.asPat()) or erasedPlace(n))
      or
      kind = TCompared() and comparedRead(n.asExpr())
    }

    // Storage only the comparison rules take for secret reaches only theirs,
    // and a scalar only a search. A function that erases by hand answers for
    // its return, exposed or not.
    predicate isSink(DataFlow::Node n, FlowState kind) {
      (
        (kind = TStored() or kind = TDeclared()) and
        (
          exists(Function f | bareReturnSink(n.asExpr(), f) |
            exposedFunction(f)
            or
            kind = TDeclared() and erasesByHand(f)
          )
          or
          bareLocalSink(n.asExpr(), _)
          or
          copiedOutOfWiper(n.asExpr())
        )
        or
        kind != TScalar() and comparedInVariableTime(n.asExpr())
        or
        searchedInVariableTime(n.asExpr())
      ) and
      not auditedSink(n.asExpr())
    }

    predicate isSink(DataFlow::Node n) { none() }

    predicate isBarrier(DataFlow::Node n) {
      publicTyped(n.asExpr())
      or
      // Tests feed secrets through public entry points on purpose.
      isTestCode(n.asExpr())
    }

    // A search stops at the one item it looks for, a scalar too.
    predicate isBarrier(DataFlow::Node n, FlowState kind) {
      declassified(n.asExpr()) and kind != TScalar()
    }

    predicate isAdditionalFlowStep(DataFlow::Node a, DataFlow::Node b) {
      secretStep(a, b) and not unresolvedQualifiedCall(b.asExpr())
    }

    predicate isAdditionalFlowStep(DataFlow::Node a, FlowState ka, DataFlow::Node b, FlowState kb) {
      ka != TDeclared() and
      kb = ka and
      secretStep(a, b) and
      unresolvedQualifiedCall(b.asExpr())
      or
      ka = TDeclared() and
      kb = TDeclared() and
      exists(CallExpr c, Function f, int i |
        pathCallTarget(c, f) and
        a.asExpr() = c.getArgList().getArg(i) and
        b.asParameter() = f.getParamList().getParam(i)
      )
      or
      // An item read out of a secret goes on as a scalar.
      ka != TScalar() and
      kb = TScalar() and
      b.asExpr().(IndexExpr).getBase() = a.asExpr() and
      scalarTyped(b.asExpr())
    }

    // A carrier holds the secret in its payload, which a sink still reads.
    predicate allowImplicitRead(DataFlow::Node n, DataFlow::ContentSet c) {
      isSink(n, _) and builtContent(c)
    }
  }

  /** Flow from secrets to places that do not erase them. */
  module Storage = TaintTracking::GlobalWithState<SecretFlowConfig>;

  /**
   * Holds if `f` is a function a `constantTimeTargets` row names, a method of
   * a type one names, one within a module or crate one names, or a workspace
   * function one of those calls, at any depth.
   */
  private predicate targetedConstantTime(Function f) {
    exists(Item target | target = itemWithin(any(ConstantTimeTargetPath p)) |
      f = target
      or
      exists(Impl i | i.getSelf() = target and f = implItem(i))
    )
    or
    P::enforcedFile(fileOf(f)) and
    exists(InvocationExpr c | c.getResolvedTarget() = f |
      targetedConstantTime(enclosingFunction(c))
    )
  }

  /**
   * Holds if `f` must decide no branch, loop bound, index or division on a
   * secret.
   *
   * That is a function a `constantTimeTargets` row reaches.
   */
  private predicate constantTimeScope(Function f) { targetedConstantTime(f) }

  /**
   * Holds if `e` decides control flow or a memory address.
   *
   * That is the condition of an `if` or a `while`, the scrutinee or a guard
   * of a `match`, an index, or the bound of a `for` over a range. A secret
   * there shows in the time or the cache lines an operation takes.
   *
   * So do the receiver of a short-circuiting adapter such as `any`, and the
   * left side of `&&` or `||`.
   *
   * Most CPUs divide in variable time, so an operand of an integer division
   * or remainder counts too.
   *
   * A debug assertion is compiled out of a release build, so it decides
   * nothing there.
   */
  private predicate decidesControl(Expr e) {
    controlScope(enclosingFunction(e)) and
    constantTimeScope(enclosingFunction(e)) and
    not inDebugAssertion(e) and
    not comparesSecretType(enclosingFunction(e)) and
    (
      e = any(IfExpr ie).getCondition()
      or
      e = any(WhileExpr we).getCondition()
      or
      e = any(MatchExpr me).getScrutinee()
      or
      e = any(MatchArm ma).getGuard().getCondition()
      or
      e = any(IndexExpr ie).getIndex()
      or
      e = any(ForExpr fe).getIterable() and e instanceof RangeExpr
      or
      e = any(MethodCallExpr mc | shortCircuits(mc)).getReceiver()
      or
      // `&&` and `||` decide whether their right side runs at all.
      e = any(BinaryLogicalOperation be).getLhs()
      or
      exists(BinaryExpr be |
        be.getOperatorName() = ["/", "%", "/=", "%="] and
        e = [be.getLhs(), be.getRhs()] and
        not isFloat(e) and
        // An overload of the workspace runs under the rule itself.
        not isWorkspaceFile(fileOf(be.(Call).getStaticTarget()))
      )
    )
  }

  /**
   * Holds if `f` compares or orders a secret type. The equality rule reports
   * those, by their shape.
   */
  private predicate comparesSecretType(Function f) {
    exists(TypeItem t | S::comparedSecret(t) |
      f =
        methodOf(t, ["core::cmp::PartialEq", "core::cmp::PartialOrd", "core::cmp::Ord"],
          ["eq", "ne", "partial_cmp", "cmp"])
    )
  }

  /**
   * Holds if `mc` calls an adapter or a search that may stop at the first item
   * that settles it. A workspace body of that name, which the flow reads, is
   * none, unless it implements `Iterator`.
   */
  private predicate shortCircuits(MethodCallExpr mc) {
    exists(string name | name = mc.getIdentifier().getText() |
      name = [iteratorAdapter(), search()] and
      opaqueCall(mc)
      or
      name = iteratorAdapter() and
      exists(Function g | g = any(IteratorTrait t).getAssocItemList().getAnAssocItem() |
        mc.getStaticTarget().implements(g)
      )
    )
  }

  /** Gets the name of an `Iterator` adapter that may stop early. */
  private string iteratorAdapter() {
    result = ["any", "all", "position", "rposition", "find", "find_map", "take_while", "skip_while"]
  }

  /** Gets the name of a search that may stop early. */
  private string search() { result = ["contains", "starts_with", "ends_with"] }

  /** Holds if `e` is a float, which divides in constant time. */
  private predicate isFloat(Expr e) { borrowedItem(e) instanceof Builtins::FloatingPointType }

  /**
   * Tracks secret material into what decides control flow or an address.
   *
   * A scalar taken from a secret stays secret here, as a branch on a bit or a
   * digit of a key reveals it. Only a conversion into a public workspace type,
   * such as a point, declassifies.
   */
  module SecretControlConfig implements DataFlow::ConfigSig {
    predicate isSource(DataFlow::Node n) {
      secretRead(n.asExpr())
      or
      secretParameter(n.asExpr())
      or
      zeroizingTyped(n.asExpr())
      or
      erasedByHand(n.asPat())
      or
      erasedPlace(n)
      or
      modeledSecret(n.asExpr()) and controlScope(enclosingFunction(n.asExpr()))
    }

    predicate isSink(DataFlow::Node n) {
      decidesControl(n.asExpr()) and not auditedSink(n.asExpr())
    }

    predicate isBarrier(DataFlow::Node n) {
      isTestCode(n.asExpr())
      or
      publicOutcome(n.asExpr())
      or
      enumerateIndex(n.asExpr())
      or
      publicTyped(n.asExpr()) and
      // A copy keeps what a row says of the value it copies, and a row that
      // names a function outranks the type it returns.
      makesValue(n.asExpr()) and
      not modeledSecret(n.asExpr())
    }

    predicate isAdditionalFlowStep(DataFlow::Node a, DataFlow::Node b) {
      secretStep(a, b) and
      // The flow follows a workspace method that a view is named after.
      not exists(MethodCallExpr mc | mc = b.asExpr() | not opaqueCall(mc))
      or
      // A method out of sight may compute its result from a secret receiver or
      // argument.
      exists(MethodCallExpr mc | b.asExpr() = mc |
        a.asExpr() = [mc.getReceiver(), mc.getArgList().getAnArg()] and
        opaqueCall(mc)
      )
      or
      // The flow follows a workspace body, and a constructor keeps each
      // argument in its field, so only a call out of sight is taken to compute
      // its result from every argument.
      exists(CallExpr c | b.asExpr() = c | a.asExpr() = c.getArgList().getAnArg() and opaqueCall(c))
      or
      // A call, the workspace's own included, may write what it computes from
      // one argument into a buffer lent beside it, as a decoder fills `out`.
      exists(Call call, Expr lent, Variable v |
        lends(call, lent, v) and
        a.asExpr() = call.getAnArgument() and
        lent != a.asExpr() and
        b.asExpr() = v.getAnAccess() and
        readAfterLending(call, b.asExpr())
      )
      or
      // The flow follows an operator the workspace overloads.
      exists(BinaryExpr be | b.asExpr() = be |
        a.asExpr() = [be.getLhs(), be.getRhs()] and
        not isWorkspaceFile(fileOf(be.(Call).getStaticTarget()))
      )
      or
      b.asExpr().(PrefixExpr).getExpr() = a.asExpr() and
      not isWorkspaceFile(fileOf(b.asExpr().(Call).getStaticTarget()))
      or
      b.asExpr().(CastExpr).getExpr() = a.asExpr()
      or
      // A range is as secret as where it starts or ends.
      a.asExpr() = [b.asExpr().(RangeExpr).getStart(), b.asExpr().(RangeExpr).getEnd()]
    }

    // A constructor keeps a secret in a field, which a sink still reads. A
    // step out of sight may compute from all a value holds, captures too.
    predicate allowImplicitRead(DataFlow::Node n, DataFlow::ContentSet c) {
      isSink(n) and builtContent(c)
      or
      readsWhole(n.asExpr()) and exists(c)
    }
  }

  /**
   * Holds if `e` makes a value of its type, by a call or a constructor, or
   * reads one out of a field or, as an index is a call, out of a list.
   */
  private predicate makesValue(Expr e) {
    e instanceof Call or e instanceof CallExpr or e instanceof StructExpr or e instanceof FieldExpr
  }

  /**
   * Holds if `e` reads the counter of a loop such as
   * `for (i, x) in xs.iter().enumerate()`. It counts iterations, which are as
   * public as the length.
   */
  private predicate enumerateIndex(Expr e) {
    exists(ForExpr fe, TuplePat tp, Variable v |
      standardEnumerate(fe.getIterable()) and
      tp = fe.getPat() and
      v.getPat() = tp.getField(0) and
      // A counter that can be set again may hold anything.
      not v.getPat().(IdentPat).isMut() and
      e = v.getAnAccess()
    )
  }

  /**
   * Holds if `e` calls `Iterator::enumerate`, or, left unresolved, is so named
   * and is called on `iter`, `iter_mut` or `into_iter`, or shares its name
   * with nothing in the workspace.
   */
  private predicate standardEnumerate(MethodCallExpr e) {
    e.getIdentifier().getText() = "enumerate" and
    if exists(e.getStaticTarget())
    then standardOrUnique(e, "enumerate")
    else (
      standardOrUnique(e.getReceiver(), ["iter", "iter_mut", "into_iter"])
      or
      standardOrUnique(e, "enumerate")
    )
  }

  /**
   * Holds if `e` calls the method `name` of the standard library, or, left
   * unresolved, nothing in the workspace shares the name.
   */
  bindingset[name]
  private predicate standardOrUnique(MethodCallExpr e, string name) {
    e.getIdentifier().getText() = name and
    if exists(e.getStaticTarget())
    then
      e.getStaticTarget()
          .getCanonicalPath()
          .regexpMatch("(<?(core|alloc|std)::|<\\[\\]>::|.*\\b(core|alloc|std)::iter::).*")
    else not exists(Function own | isWorkspaceFile(fileOf(own)) and nameOf(own) = name)
  }

  /**
   * Holds if `e` goes into a call, a method or an operator that may compute
   * from all of it. Whether an `Option` or a `Result` holds a value does not
   * depend on the value.
   */
  private predicate readsWhole(Expr e) {
    exists(MethodCallExpr mc | opaqueCall(mc) |
      e = mc.getArgList().getAnArg()
      or
      e = mc.getReceiver() and
      not mc.getStaticTarget().getCanonicalPath() =
        [
          "<core::option::Option>::is_some", "<core::option::Option>::is_none",
          "<core::result::Result>::is_ok", "<core::result::Result>::is_err"
        ]
    )
    or
    exists(CallExpr c | opaqueCall(c) | e = c.getArgList().getAnArg())
    or
    e = [any(BinaryExpr be).getLhs(), any(BinaryExpr be).getRhs()]
    or
    e = any(PrefixExpr pe).getExpr()
  }

  /** Gets the control flow node of `n`. */
  private CfgNode cfgNode(AstNode n) { result.getAstNode() = n }

  /** Holds if `call` lends `v` as `lent`, a buffer it may write into. */
  private predicate lends(Call call, Expr lent, Variable v) {
    lent = call.getAnArgument() and
    (
      lent.(RefExpr).isMut() and placeRoot(lent.(RefExpr).getExpr()) = v.getAnAccess()
      or
      lent = v.getAnAccess() and
      (
        any(LetStmt s | s.getPat() = v.getPat()).getInitializer().(RefExpr).isMut() or
        any(Param p | p.getPat() = v.getPat()).getTypeRepr().(RefTypeRepr).isMut()
      )
    )
  }

  /** Holds if `call` may write into `v`, lent to it or to an opaque call. */
  private predicate lentTo(Call call, Variable v) {
    lends(call, _, v)
    or
    exists(Expr to | opaqueStepVia(call, _, to) |
      to != call and v = to.(VariableAccess).getVariable()
    )
  }

  /**
   * Holds if `e` reads or borrows a local after `call` lends it. A read in
   * another callable, such as a closure, may run at any time.
   */
  private predicate readAfterLending(Call call, VariableAccess e) {
    not e instanceof VariableWriteAccess and
    (
      afterLending(call, e.getVariable(), cfgNode(e))
      or
      lentTo(call, e.getVariable()) and
      e.getEnclosingCallable() != call.getEnclosingCallable()
    )
  }

  /**
   * Holds if `n` runs after `call` lends `v`, before `v` is bound or assigned
   * again, so a read at `n` may see what the call wrote.
   */
  private predicate afterLending(Call call, Variable v, CfgNode n) {
    (
      lentTo(call, v) and n = cfgNode(call).getASuccessor()
      or
      exists(CfgNode m | afterLending(call, v, m) and n = m.getASuccessor())
    ) and
    not n = cfgNode(v.getPat()) and
    not n = cfgNode(any(AssignmentExpr ae | ae.getLhs() = v.getAnAccess()))
  }

  /**
   * Holds if `mc` calls a length or capacity of the standard library, or of a
   * dependency's container that derefs to a slice or a `str`, public whatever
   * the items are.
   */
  private predicate publicOutcome(MethodCallExpr mc) {
    exists(string name | name = ["len", "is_empty", "capacity"] |
      standardOrUnique(mc, name)
      or
      exists(Impl i | mc.getStaticTarget() = implItem(i) |
        nameOf(mc.getStaticTarget()) = name and
        not exists(i.getTrait()) and
        not isWorkspaceFile(fileOf(i)) and
        derefsToView(i.getSelf())
      )
    )
  }

  /** Holds if `t` derefs to a slice or a `str`. */
  private predicate derefsToView(TypeItem t) {
    exists(Impl i, TypeAlias target |
      i.getSelf() = t and
      i.getTrait().getCanonicalPath() = "core::ops::deref::Deref" and
      target = implItem(i) and
      target.getName().getText() = "Target"
    |
      target.getTypeRepr() instanceof SliceTypeRepr or
      resolvePath(target.getTypeRepr().(PathTypeRepr).getPath()) instanceof Builtins::Str
    )
  }

  /** Flow from secret material to what decides control flow or an address. */
  module Control = TaintTracking::Global<SecretControlConfig>;

  /** Holds if secret material decides the control flow or address at `e`. */
  predicate secretControlEscape(Expr e) {
    exists(DataFlow::Node sink | e = sink.asExpr() | Control::flowTo(sink))
  }

  /** Holds if secret material reaches the sink `e`. */
  private predicate secretReaches(Expr e) {
    exists(DataFlow::Node sink | e = sink.asExpr() | Storage::flowTo(sink))
  }

  /** Holds if secret material is returned by `e` as bare bytes. */
  predicate bareReturnEscape(Expr e) { secretReaches(e) and bareReturnSink(e, _) }

  /** Holds if secret material is held in the local `p` binds, never erased. */
  predicate unwipedLocalEscape(IdentPat p) {
    exists(Expr e | secretReaches(e) and bareLocalSink(e, p))
  }

  /** Holds if `e` copies secret material out of `Zeroizing` by value. */
  predicate copiedOutEscape(DerefExpr e) { secretReaches(e) and copiedOutOfWiper(e) }

  /** Holds if `e` is secret material compared with an early-exit operator. */
  predicate variableTimeCompareEscape(Expr e) { secretReaches(e) and comparedInVariableTime(e) }

  /** Holds if `e` is secret material an early-stopping adapter searches. */
  predicate variableTimeSearchEscape(Expr e) { secretReaches(e) and searchedInVariableTime(e) }
}
