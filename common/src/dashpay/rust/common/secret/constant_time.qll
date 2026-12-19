/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Knows the few shapes of `eq` and of ordering that run in
 *              constant time. Any other shape may stop at the first difference.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.paths
import dashpay.rust.common.secret.subtle
import dashpay.rust.common.traits
import dashpay.rust.common.types
import rust
private import codeql.rust.frameworks.stdlib.Stdlib
private import codeql.rust.internal.PathResolution
private import codeql.rust.internal.typeinference.Type as T
private import codeql.rust.internal.typeinference.TypeInference as TI
private import codeql.rust.internal.typeinference.TypeMention

/**
 * Holds if the `eq` of the dependency type at `path` runs in constant time.
 *
 * The extractor leaves dependency bodies out. Rows live in
 * `defaults.model.yml`.
 */
extensible predicate constantTimeTypes(string path);

/** A path a `constantTimeTypes` row names. */
private class ConstantTimeType extends ModelPath {
  ConstantTimeType() { constantTimeTypes(this) }
}

/**
 * Holds if `mc` calls the method `name` of the standard library.
 *
 * Inference leaves many of these unresolved, and then nothing in the workspace
 * may share the name.
 */
private predicate callsStandard(MethodCallExpr mc, string name) {
  mc.getIdentifier().getText() = name and
  name = ["iter", "zip", "fold", "len"] and
  if exists(mc.getStaticTarget())
  then
    // Only the standard library adds methods to a slice itself, `<[]>`.
    mc.getStaticTarget().getCanonicalPath().regexpMatch("(<?(core|alloc|std)::|<\\[\\]>::).*")
  else not exists(Function own | isWorkspaceFile(fileOf(own)) and nameOf(own) = name)
}

/**
 * Holds if `f` decides by `subtle` alone: its body is `ct_eq` turned into a
 * `bool`, or such answers joined with `&`.
 *
 * Anything beside it may stop at the first difference.
 */
private predicate decidesByCtEq(Function f) {
  exists(StmtList body | body = f.getFunctionBody().getStmtList() |
    body.getNumberOfStatements() = 0 and ctEqAnswer(body.getTailExpr())
  )
}

/** Holds if `e` is a `ct_eq` turned into a `bool`, or two joined with `&`. */
private predicate ctEqAnswer(Expr e) {
  exists(Expr p | p = plain(e) |
    callsCtEq(p.(MethodCallExpr).getReceiver()) and
    p.(MethodCallExpr).getIdentifier().getText() = "into"
    or
    callsCtEq(p.(CallExpr).getArgList().getArg(0)) and
    p.(CallExpr).getArgList().getNumberOfArgs() = 1 and
    pathName(p.(CallExpr).getFunction().(PathExpr).getPath()) = "from"
    or
    callsCtEq(p.(EqualsOperation).getLhs().(MethodCallExpr).getReceiver()) and
    p.(EqualsOperation).getLhs().(MethodCallExpr).getIdentifier().getText() = "unwrap_u8" and
    p.(EqualsOperation).getRhs().(LiteralExpr).getTextValue() = "1"
    or
    p.(BinaryExpr).getOperatorName() = "&" and
    ctEqAnswer(p.(BinaryExpr).getLhs()) and
    ctEqAnswer(p.(BinaryExpr).getRhs())
  )
}

/** Holds if `e` calls the `ct_eq` of a constant-time trait. */
private predicate callsCtEq(Expr e) { callsCt(e, "ct_eq", ["ConstantTimeEq", "CtEq"]) }

/**
 * Holds if `e` calls `name` of one of `traits`, as `subtle` and `ctutils`
 * define them, as a method or by its path.
 *
 * Inference leaves many of these unresolved, and then nothing in the workspace
 * may share the name.
 */
bindingset[name, traits]
private predicate callsCt(Expr e, string name, string traits) {
  exists(Call c, string either |
    c = plain(e) and callName(c) = name and either = traits.replaceAll(",", "|")
  |
    if exists(c.getStaticTarget())
    then c.getStaticTarget().getCanonicalPath().regexpMatch(".*\\b(" + either + ")>?::" + name)
    else
      not exists(Function own | isWorkspaceFile(fileOf(own)) and nameOf(own) = name |
        not own = implItem(any(Impl i | implTraitName(i).regexpMatch(either))) and
        not own = any(Trait t | nameOf(t).regexpMatch(either)).getAssocItemList().getAnAssocItem()
      )
  )
}

/** Holds if `e` is a literal zero. */
private predicate isZero(LiteralExpr e) { e.getTextValue().regexpMatch("0(_?[iu][a-z0-9]+)?") }

/**
 * Holds if a `cfg` in or around `n` may swap in code that is not seen. It may
 * stand on the module that loads the file.
 */
private predicate underCfg(AstNode n) {
  exists(Attr a | a.getMeta() instanceof CfgMeta |
    a.getParentNode+() = n or a.getParentNode() = n.getParentNode+()
  )
  or
  exists(Module m | fileImport(m, any(SourceFile s | s.getFile() = fileOf(n))) | underCfg(m))
}

/** Holds if `e` names a variable, or a field of one. */
private predicate isPlace(Expr e) {
  e instanceof VariableAccess or e.(FieldExpr).getContainer() instanceof VariableAccess
}

/** Gets the path in the type of `e` to what it names, through one borrow. */
private TI::TypePath heldPath(Expr e) {
  isPlace(e) and
  exists(T::Type t | t = TI::inferType(e) |
    if t instanceof T::RefType
    then result = TI::TypePath::singleton(t.getPositionalTypeParameter(0))
    else result = TI::TypePath::nil()
  )
}

/** Holds if `e` names an array or a slice of scalars, with known operators. */
private predicate isScalars(Expr e) {
  exists(TI::TypePath path, T::Type list |
    path = heldPath(e) and
    list = TI::inferType(e, path) and
    (list instanceof T::ArrayType or list instanceof T::SliceType) and
    TI::inferType(e, path.append(TI::TypePath::singleton(list.getPositionalTypeParameter(0))))
        .(T::DataType)
        .getTypeItem() instanceof ScalarItem
  )
}

/** Holds if `e` names a scalar. */
private predicate isScalar(Expr e) {
  TI::inferType(e, heldPath(e)).(T::DataType).getTypeItem() instanceof ScalarItem
}

/** Gets `e` without the parentheses or the `unsafe` block around it. */
private Expr plain(Expr e) {
  not e instanceof ParenExpr and not e instanceof BlockExpr and result = e
  or
  result = plain(e.(ParenExpr).getExpr())
  or
  exists(StmtList list | list = e.(BlockExpr).getStmtList() |
    e.(BlockExpr).isUnsafe() and
    list.getNumberOfStatements() = 0 and
    result = plain(list.getTailExpr())
  )
}

/** Holds if `e` walks all of two lists of scalars side by side. */
private predicate walksBoth(Expr e) {
  exists(MethodCallExpr zip, Expr list, Expr other |
    zip = e and
    callsStandard(zip, "zip") and
    callsStandard(zip.getReceiver(), "iter") and
    list = zip.getReceiver().(MethodCallExpr).getReceiver() and
    other = zip.getArgList().getArg(0)
  |
    pairsUp(list, other)
    or
    callsStandard(other, "iter") and pairsUp(list, other.(MethodCallExpr).getReceiver())
  )
}

/**
 * Holds if `a` and `b` are lists of scalars of one length.
 *
 * Two slices pass as well. An `eq` may not name one, so they are what a helper
 * takes, and whoever calls it is asked for the length.
 */
private predicate pairsUp(Expr a, Expr b) {
  isScalars(a) and
  isScalars(b) and
  (
    isSlice(a) and isSlice(b)
    or
    not isSlice(a) and not isSlice(b) and sameLength(a, b)
  )
}

/** Holds if `e` names a slice. */
private predicate isSlice(Expr e) { TI::inferType(e, heldPath(e)) instanceof T::SliceType }

/** Holds if the arrays `a` and `b` are one place, or written as one size. */
private predicate sameLength(Expr a, Expr b) {
  (
    sameList(a, b)
    or
    exists(Expr m, Expr n | m = writtenLength(a) and n = writtenLength(b) | sameNumber(m, n))
  ) and
  // A parameter of the type may stand for two lengths, if the `eq` takes more
  // than `Self`.
  (
    (
      writtenLength(a) instanceof PathExpr and
      not resolvePath(writtenLength(a).(PathExpr).getPath()) instanceof Const and
      a instanceof FieldExpr
    )
    implies
    comparesSelfOnly(enclosingFunction(a))
  )
}

/** Holds if `eq` is of an `impl PartialEq for`, which names no other type. */
private predicate comparesSelfOnly(Function eq) {
  exists(Impl i | eq = implItem(i) |
    not exists(i.getTraitTy().(PathTypeRepr).getPath().getSegment().getGenericArgList())
  )
}

/** Gets the length in the type that `list` is written with. */
private Expr writtenLength(Expr list) {
  result = writtenType(list).(ArrayTypeRepr).getConstArg().getExpr()
}

/** Holds if `m` and `n` are one literal, or name one constant. */
private predicate sameNumber(Expr m, Expr n) {
  m.(LiteralExpr).getTextValue() = n.(LiteralExpr).getTextValue() or
  resolvePath(m.(PathExpr).getPath()) = resolvePath(n.(PathExpr).getPath())
}

/** Holds if `pair` is `(x, y)`, which binds an item of each list. */
private predicate bindsPair(TuplePat pair, Variable x, Variable y) {
  pair.getNumberOfFields() = 2 and
  x.getPat() = pair.getField(0).(IdentPat) and
  y.getPat() = pair.getField(1).(IdentPat)
}

/** Holds if `e` is `x ^ y`. */
private predicate xorsPair(Expr e, Variable x, Variable y) {
  exists(BinaryExpr xor | xor = plain(e) and xor.getOperatorName() = "^" |
    xor.getLhs() = x.getAnAccess() and xor.getRhs() = y.getAnAccess()
  )
}

/** Holds if `e` is `list[i] ^ b[i]`, on lists of scalars. */
private predicate xorsItems(Expr e, Variable i, Expr list) {
  exists(BinaryExpr xor | xor = plain(e) and xor.getOperatorName() = "^" |
    list = xor.getLhs().(IndexExpr).getBase() and
    pairsUp(list, xor.getRhs().(IndexExpr).getBase()) and
    forall(Expr side | side = [xor.getLhs(), xor.getRhs()] |
      side.(IndexExpr).getIndex() = i.getAnAccess()
    )
  )
}

/** Holds if `e` folds `acc | (x ^ y)` over all of two lists of scalars. */
private predicate foldsDifferences(Expr e) {
  exists(MethodCallExpr fold, ClosureExpr closure, Variable acc, Variable x, Variable y |
    fold = plain(e) and
    callsStandard(fold, "fold") and
    walksBoth(fold.getReceiver()) and
    isZero(fold.getArgList().getArg(0)) and
    closure = fold.getArgList().getArg(1) and
    acc.getPat() = closure.getParamList().getParam(0).getPat() and
    bindsPair(closure.getParamList().getParam(1).getPat(), x, y) and
    exists(BinaryExpr or_ | or_ = plain(closure.getClosureBody()) |
      or_.getOperatorName() = "|" and
      or_.getLhs() = acc.getAnAccess() and
      xorsPair(or_.getRhs(), x, y)
    )
  )
}

/** Holds if `loop` does nothing but gather every difference in `acc`. */
private predicate gathersDifferences(ForExpr loop, Variable acc) {
  exists(StmtList body, BinaryExpr gather |
    body = loop.getLoopBody().(BlockExpr).getStmtList() and
    (
      body.getNumberOfStatements() = 1 and
      not exists(body.getTailExpr()) and
      gather = body.getStatement(0).(ExprStmt).getExpr()
      or
      body.getNumberOfStatements() = 0 and gather = body.getTailExpr()
    ) and
    gather.getOperatorName() = "|=" and
    gather.getLhs() = acc.getAnAccess()
  |
    exists(Variable x, Variable y |
      walksBoth(loop.getIterable()) and
      bindsPair(loop.getPat(), x, y) and
      xorsPair(gather.getRhs(), x, y)
    )
    or
    exists(Variable i |
      i.getPat() = loop.getPat() and
      exists(Expr list |
        xorsItems(gather.getRhs(), i, list) and countsToLength(loop.getIterable(), list)
      )
    )
  )
}

/** Gets the type that `list` is written with, or what that borrows. */
private TypeRepr writtenType(Expr list) {
  exists(TypeRepr written |
    written = list.(FieldExpr).getStructField().getTypeRepr() or
    written = list.(FieldExpr).getTupleField().getTypeRepr() or
    written = any(Param p | p.getPat() = list.(VariableAccess).getVariable().getPat()).getTypeRepr()
  |
    result = [written, written.(RefTypeRepr).getTypeRepr()]
  )
}

/** Holds if `a` and `b` name one variable, or one field of any two values. */
private predicate sameList(Expr a, Expr b) {
  a.(VariableAccess).getVariable() = b.(VariableAccess).getVariable()
  or
  a.(FieldExpr).getStructField() = b.(FieldExpr).getStructField()
  or
  a.(FieldExpr).getTupleField() = b.(FieldExpr).getTupleField()
}

/** Holds if `e` is `0..n`, where `n` is how many items `list` has. */
private predicate countsToLength(RangeExpr e, Expr list) {
  isScalars(list) and
  isZero(e.getStart()) and
  (
    callsStandard(e.getEnd(), "len") and
    sameList(e.getEnd().(MethodCallExpr).getReceiver(), list)
    or
    sameNumber(e.getEnd(), writtenLength(list))
  )
}

/**
 * Holds if `f` names a slice of scalars. Two slices may differ in length, and
 * then only as much as both hold is looked at.
 */
private predicate namesSlice(Function f) {
  exists(Expr e | isScalars(e) and isSlice(e) and enclosingFunction(e) = f)
}

/** Holds if `e` is `acc == 0`, or reads `acc` behind a barrier first. */
private predicate testsGathered(Expr e, Variable acc) {
  exists(EqualsOperation eq, Expr read | eq = plain(e) and read = plain(eq.getLhs()) |
    isZero(eq.getRhs()) and
    (
      read = acc.getAnAccess()
      or
      read.(Call).getStaticTarget().getCanonicalPath() =
        ["core::ptr::read_volatile", "core::hint::black_box"] and
      [
        read.(CallExpr).getArgList().getArg(0),
        read.(CallExpr).getArgList().getArg(0).(RefExpr).getExpr()
      ] = acc.getAnAccess()
    )
  )
}

/** Holds if `e` compares scalars and joins the answers without a branch. */
private predicate joinsScalars(Expr e) {
  exists(EqualsOperation eq | eq = plain(e) |
    isScalar(eq.getLhs()) and
    isScalar(eq.getRhs())
  )
  or
  exists(BinaryExpr and_ | and_ = plain(e) and and_.getOperatorName() = "&" |
    joinsScalars(and_.getLhs()) and joinsScalars(and_.getRhs())
  )
}

/** Holds if the body of `f` is one of the shapes that look at every item. */
private predicate looksAtAll(Function f) {
  not f.isAsync() and
  not underCfg(f) and
  exists(StmtList body | body = f.getFunctionBody().getStmtList() |
    body.getNumberOfStatements() = 0 and
    exists(Expr tail | tail = plain(body.getTailExpr()) |
      foldsDifferences(tail.(EqualsOperation).getLhs()) and
      isZero(tail.(EqualsOperation).getRhs())
      or
      joinsScalars(tail)
      or
      handsOver(tail)
    )
    or
    exists(Variable acc |
      body.getNumberOfStatements() = 2 and
      acc.getPat() = body.getStatement(0).(LetStmt).getPat() and
      isZero(body.getStatement(0).(LetStmt).getInitializer()) and
      gathersDifferences(body.getStatement(1).(ExprStmt).getExpr(), acc) and
      testsGathered(body.getTailExpr(), acc)
    )
  )
}

/** Holds if `c` hands two places to a helper that looks at all of both. */
private predicate handsOver(CallExpr c) {
  exists(Function helper | helper = c.(Call).getStaticTarget() |
    isWorkspaceFile(fileOf(helper)) and
    // Another impl of a trait may run in place of the one that is seen.
    not exists(Impl i | helper = implItem(i) and exists(i.getTraitTy())) and
    not helper = any(Trait t).getAssocItemList().getAnAssocItem() and
    looksAtAll(helper)
  ) and
  c.getArgList().getNumberOfArgs() = 2 and
  // Anything else may run a `deref` on the way to the helper.
  exists(Expr a, Expr b | a = lentPlace(c, 0) and b = lentPlace(c, 1) |
    pairsUp(a, b) and not isSlice(a)
    or
    isScalar(a) and isScalar(b)
  )
}

/** Gets the place that `c` hands on as argument `i`, as it is or borrowed. */
private Expr lentPlace(CallExpr c, int i) {
  exists(Expr arg | arg = c.getArgList().getArg(i) |
    if arg instanceof RefExpr then result = arg.(RefExpr).getExpr() else result = arg
  )
}

/** Gets a list of fields of `t`: those of a struct, or of one variant. */
private FieldList fieldsOf(TypeItem t) {
  result = t.(Struct).getFieldList() or
  result = t.(Enum).getVariantList().getAVariant().getFieldList()
}

/** Gets the type of a field in `fields` that holds something. */
private FieldTypeRepr typeIn(FieldList fields) {
  result
      .spells([
          fields.(StructFieldList).getAField().getTypeRepr(),
          fields.(TupleFieldList).getAField().getTypeRepr()
        ]) and
  not holdsNothing(result)
}

/** Holds if `i` is a carrier whose `eq` is that of the one value it carries. */
private predicate carriesOne(TypeItem i) {
  i instanceof OptionEnum or
  i instanceof ZeroizingStruct or
  i.(Addressable).getCanonicalPath() = "alloc::boxed::Box"
}

/**
 * Holds if comparing a field written as `tr` may stop part way through it.
 *
 * A type that does not resolve, as one that a macro writes, may be anything.
 */
private predicate mayStopIn(FieldTypeRepr tr) {
  not exists(tr.getItem())
  or
  exists(TypeItem i | i = tr.getItem() and not i instanceof ScalarItem |
    if carriesOne(i)
    then
      exists(FieldTypeRepr c | c = carriedRepr(tr) and not holdsNothing(c) | mayStopIn(c))
      or
      not exists(FieldTypeRepr c | c = carriedRepr(tr) and not holdsNothing(c))
    else (
      isWorkspaceFile(fileOf(i)) and mayCompareInVariableTime(i)
      or
      not isWorkspaceFile(fileOf(i)) and
      not i = itemOf(any(ConstantTimeType p))
    )
  )
}

/** Gets a workspace type that a field of `t` mentions. */
private TypeItem partOf(TypeItem t) {
  result = mentionedItem(fieldTypeRepr(t)) and
  isWorkspaceFile(fileOf(t)) and
  isWorkspaceFile(fileOf(result))
}

/**
 * Holds if `eq` is what the standard derive writes for `t`.
 *
 * A derive of another crate may write any `eq`, so the body must match a pair
 * of values and call nothing but `eq` on what that binds.
 */
private predicate standardDerive(TypeItem t, Function eq) {
  exists(Impl i |
    i = t.getADeriveMacroExpansion().getItem(_) and
    i.getSelf() = t and
    eq = implItem(i) and
    eq = methodOf(t, "core::cmp::PartialEq", "eq")
  ) and
  exists(TupleExpr pair |
    pair = eq.getFunctionBody().getStmtList().getTailExpr().(MatchExpr).getScrutinee() and
    pair.getNumberOfFields() = 2 and
    forall(Expr side | side = pair.getAField() | side instanceof VariableAccess)
  ) and
  not exists(Call c | enclosingFunction(c) = eq |
    not c.(MethodCallExpr).getIdentifier().getText() = "eq" and
    not calledName(c) = "discriminant_value" and
    not c instanceof BinaryExpr
    or
    not c.(MethodCallExpr).getReceiver() instanceof VariableAccess and
    c instanceof MethodCallExpr
  )
}

/** Holds if another type has an `eq` of its own that takes a `t`. */
private predicate comparesFromOutside(TypeItem t) {
  exists(Impl i, TypeMention compared |
    implTraitPath(i) = "core::cmp::PartialEq" and
    isWorkspaceFile(fileOf(i)) and
    compared = i.getTraitTy() and
    compared.getTypeAt(_).(T::DataType).getTypeItem() = t and
    not i.getSelf() = t
  )
}

/**
 * Holds if comparing two values of `t` may take a time that depends on them.
 *
 * Beyond a call to `ct_eq`, an `eq` is cleared only by a shape known to look at
 * everything, or by a derive over one field. With more, it goes on to the next
 * only when the last was equal.
 */
predicate mayCompareInVariableTime(TypeItem t) {
  not decidesByCtEq(methodOf(t, "core::cmp::PartialEq", "eq")) and
  (
    not implementsTrait(t, "core::cmp::PartialEq")
    or
    count(methodOf(t, "core::cmp::PartialEq", "eq")) != 1
    or
    exists(methodOf(t, "core::cmp::PartialEq", "ne"))
    or
    comparesFromOutside(t)
    or
    underCfg(t)
    or
    exists(Function eq | eq = methodOf(t, "core::cmp::PartialEq", "eq") |
      not standardDerive(t, eq) and
      (not looksAtAll(eq) or namesSlice(eq))
      or
      standardDerive(t, eq) and
      (
        t instanceof Union
        or
        // A type that holds itself compares one link after another.
        partOf+(t) = t
        or
        mayStopIn(typeIn(fieldsOf(t)))
        or
        count(typeIn(fieldsOf(t))) >
          count(FieldList fields | exists(typeIn(fields)) and fields = fieldsOf(t))
      )
    )
  )
}

/**
 * Holds if ordering two values of `t` may take a time that depends on them.
 *
 * A derived order is cleared only over one field that orders in constant time.
 * One written by hand must use `subtle` and never branch. One that is not seen,
 * as a `cfg_attr` derives it, may be either.
 */
predicate mayOrderInVariableTime(TypeItem t) {
  exists(Function f |
    f =
      methodOf(t, ["core::cmp::PartialOrd", "core::cmp::Ord"],
        ["partial_cmp", "cmp", "lt", "le", "gt", "ge"])
  |
    derivedIn(t, f) and
    (
      t instanceof Union
      or
      partOf+(t) = t
      or
      mayOrderIn(typeIn(fieldsOf(t)))
      or
      count(typeIn(fieldsOf(t))) >
        count(FieldList fields | exists(typeIn(fields)) and fields = fieldsOf(t))
    )
    or
    not derivedIn(t, f) and
    not ordersByCtCompare(f) and
    not handsToCmp(t, f)
  )
  or
  exists(string trait | trait = ["core::cmp::PartialOrd", "core::cmp::Ord"] |
    hasTrait(t, trait) and
    (underCfg(t) or not implementsTrait(t, trait))
  )
}

/** Holds if `f` is of an impl that a derive of `t` writes. */
private predicate derivedIn(TypeItem t, Function f) {
  f = implItem(t.getADeriveMacroExpansion().getItem(_).(Impl))
}

/**
 * Holds if ordering a field written as `tr` may stop part way through it.
 *
 * Nothing vouches for the order of a dependency's type.
 */
private predicate mayOrderIn(FieldTypeRepr tr) {
  not exists(tr.getItem())
  or
  exists(TypeItem i | i = tr.getItem() and not i instanceof ScalarItem |
    if carriesOne(i)
    then
      exists(FieldTypeRepr c | c = carriedRepr(tr) and not holdsNothing(c) | mayOrderIn(c))
      or
      not exists(FieldTypeRepr c | c = carriedRepr(tr) and not holdsNothing(c))
    else (
      isWorkspaceFile(fileOf(i)) and mayOrderInVariableTime(i)
      or
      not isWorkspaceFile(fileOf(i))
    )
  )
}

/**
 * Holds if `f`, a `partial_cmp` of `t`, is `Some(self.cmp(other))`, and that
 * `cmp` is the `Ord::cmp` of `t`, written by hand through `subtle`.
 */
private predicate handsToCmp(TypeItem t, Function f) {
  nameOf(f) = "partial_cmp" and
  exists(CallExpr some, MethodCallExpr cmp |
    f.getFunctionBody().getStmtList().getNumberOfStatements() = 0 and
    some = plain(f.getFunctionBody().getStmtList().getTailExpr()) and
    calledName(some) = "Some" and
    cmp = plain(some.getArgList().getArg(0)) and
    cmp.getIdentifier().getText() = "cmp" and
    cmp.getReceiver().(VariableAccess).getVariable().getSelfParam() = f.getSelfParam() and
    cmp.getStaticTarget() = methodOf(t, "core::cmp::Ord", "cmp") and
    not derivedIn(t, cmp.getStaticTarget()) and
    ordersByCtCompare(cmp.getStaticTarget())
  )
}

/**
 * Holds if `f` orders through `subtle`, and never branches or compares more
 * than scalars on its way.
 *
 * Every call in it must be one of those few, on scalars.
 */
private predicate ordersByCtCompare(Function f) {
  not f.isAsync() and
  not underCfg(f) and
  exists(Call ct | enclosingFunction(ct) = f |
    callsCt(ct, ["ct_gt", "ct_lt"], "ConstantTimeGreater,ConstantTimeLess,CtGt,CtLt")
  ) and
  not exists(AstNode n | enclosingFunction(n) = f |
    n instanceof IfExpr or
    n instanceof MatchExpr or
    n instanceof LoopingExpr or
    n instanceof TryExpr or
    n instanceof ReturnExpr or
    n instanceof ClosureExpr or
    n.(BinaryExpr).getOperatorName() = ["&&", "||"]
  ) and
  forall(Call c | enclosingFunction(c) = f |
    callsCt(c, ["ct_gt", "ct_lt"], "ConstantTimeGreater,ConstantTimeLess,CtGt,CtLt") and
    forall(Expr side | side = operandOf(c) | scalarSide(side))
    or
    callName(c) = ["unwrap_u8", "into", "from", "Some"] and
    if exists(c.getStaticTarget())
    then not isWorkspaceFile(fileOf(c.getStaticTarget()))
    else not exists(Function own | isWorkspaceFile(fileOf(own)) and nameOf(own) = callName(c))
    or
    // An operator, such as the `-` of two answers. Comparisons are below.
    c instanceof Operation and
    forall(Expr side | side = c.(Operation).getAnOperand() | scalarSide(side))
    or
    callName(c) = ["cmp", "partial_cmp", "eq", "lt", "gt", "le", "ge"] and
    forall(Expr side | side = operandOf(c) | scalarSide(side))
  ) and
  forall(Expr side | side = any(ComparisonOperation c | enclosingFunction(c) = f).getAnOperand() |
    scalarSide(side)
  )
}

/** Gets the name that `c` calls, by a method or by its path. */
private string callName(Call c) {
  result = c.(MethodCallExpr).getIdentifier().getText() or
  result = pathName(c.(CallExpr).getFunction().(PathExpr).getPath())
}

/** Gets what `c` is called on or with: its receiver and its arguments. */
private Expr operandOf(Call c) {
  result = [c.(MethodCallExpr).getReceiver(), c.(MethodCallExpr).getArgList().getAnArg()] or
  result = c.(CallExpr).getArgList().getAnArg()
}

/** Holds if `e` is a scalar, a number in the source, or a borrow of either. */
private predicate scalarSide(Expr e) {
  exists(Expr v | v = [e, e.(RefExpr).getExpr()] |
    TI::inferType(v).(T::DataType).getTypeItem() instanceof ScalarItem or
    v instanceof LiteralExpr
  )
}
