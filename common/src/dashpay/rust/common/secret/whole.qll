/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Knows the few shapes of code that erase the whole of a place,
 *              every time they run. Any other shape may erase less.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.places
import dashpay.rust.common.traits
import dashpay.rust.common.types
import rust
private import codeql.rust.internal.PathResolution
private import codeql.rust.internal.typeinference.Type as T
private import codeql.rust.internal.typeinference.TypeInference as TI

/** Holds if `c` goes to an erase that the `zeroize` crate provides. */
private predicate callsErase(Call c) {
  exists(Function erase | erase.getCanonicalPath() = "<zeroize::Zeroize>::zeroize" |
    c.getStaticTarget().implements(erase) and
    not isWorkspaceFile(fileOf(c.getStaticTarget()))
    or
    // A workspace impl may do less, and either call could reach it.
    (
      c.getStaticTarget() = erase
      or
      not exists(c.getStaticTarget()) and
      c.(MethodCallExpr).getIdentifier().getText() = "zeroize"
    ) and
    not exists(Function own | isWorkspaceFile(fileOf(own)) and nameOf(own) = "zeroize")
  )
}

/** Holds if `a` is a `cfg`, or a `cfg_attr` that adds one. */
private predicate asksCfg(Attr a) { exists(CfgMeta m | m.getParentNode+() = a) }

/**
 * Holds if a `cfg` in or around `n` may swap in code that is not seen. It may
 * stand on the module that loads the file.
 */
predicate underCfg(AstNode n) {
  exists(Attr a | asksCfg(a) | a.getParentNode+() = n or a.getParentNode() = n.getParentNode+())
  or
  exists(Module m | fileImport(m, any(SourceFile s | s.getFile() = fileOf(n))) | underCfg(m))
}

/** Holds if `e` is a zero, or an array of them. */
private predicate zeroValue(Expr e) {
  e.(LiteralExpr).getTextValue().regexpMatch("(0[0_]*|0[xbo][0_]+)(_?[iu](8|16|32|64|128|size))?")
  or
  zeroValue([e.(ArrayRepeatExpr).getRepeatOperand(), e.(ParenExpr).getExpr()])
}

/** Gets what `e` is, or what it wraps as the only thing in a block. */
private Expr unwrapped(Expr e) {
  result = e and not e instanceof BlockExpr
  or
  exists(BlockExpr b | b = e and not b.isAsync() and not b.isConst() and not b.isGen() |
    b.getStmtList().getNumberOfStatements() = 0 and
    result = unwrapped(b.getStmtList().getTailExpr())
    or
    b.getStmtList().getNumberOfStatements() = 1 and
    not exists(b.getStmtList().getTailExpr()) and
    result = unwrapped(b.getStmtList().getStatement(0).(ExprStmt).getExpr())
  )
}

/** Gets the statement at position `i` of `list`, or its tail, which is last. */
private AstNode elementAt(StmtList list, int i) {
  result = list.getStatement(i)
  or
  i = list.getNumberOfStatements() and result = list.getTailExpr()
}

/** Gets the expression that runs at position `i` of `list`. */
private Expr stepOf(StmtList list, int i) {
  result = unwrapped(list.getStatement(i).(ExprStmt).getExpr())
  or
  i = list.getNumberOfStatements() and result = unwrapped(list.getTailExpr())
}

/** Holds if the pattern `p` binds `v` to the value itself, not to a copy. */
private predicate bindsItem(Pat p, Variable v) {
  v.getPat() = p and not p.(IdentPat).isMut() and not p.(IdentPat).isRef()
}

/**
 * Holds if `place` is an array, or a `Box` of one, whose items are all of it.
 *
 * Any other type may hand a callee, or a loop, less than it holds: through a
 * `deref`, an iterator of its own, or a length.
 */
private predicate isWholeStorage(Expr place) {
  arrayTyped(place)
  or
  inferredItem(place).(Addressable).getCanonicalPath() = "alloc::boxed::Box" and
  TI::inferType(place, TI::TypePath::singleton(TI::inferType(place).getPositionalTypeParameter(0)))
    instanceof T::ArrayType
}

/** Holds if `e` lends the whole of `place` for writing, or names it. */
private predicate lendsWhole(Expr e, Expr place) {
  place = e
  or
  e.(RefExpr).isMut() and lendsWhole(e.(RefExpr).getExpr(), place)
  or
  lendsWhole(e.(ParenExpr).getExpr(), place)
  or
  // `&mut *buf` and `*buf` are what `buf` borrows.
  e.(DerefExpr).getExpr() = place and place instanceof VariableAccess
}

/**
 * Holds if `e` erases the whole of `place`, and does nothing else.
 *
 * It is a call that erases, or a loop that erases every item of `place`.
 */
private predicate erasesWhole(Expr e, Expr place) {
  callsErase(e) and
  lendsWhole([e.(MethodCallExpr).getReceiver(), e.(CallExpr).getArgList().getArg(0)], place)
  or
  e.(Call).getStaticTarget().getCanonicalPath() = "core::ptr::write_volatile" and
  zeroValue(e.(CallExpr).getArgList().getArg(1)) and
  writesWhole(e.(CallExpr).getArgList().getArg(0), place)
  or
  exists(int i | erasesParam(e.(Call).getStaticTarget(), i) |
    lendsWhole(e.(MethodCallExpr).getArgList().getArg(i), place)
    or
    // A path call to a method passes the receiver first.
    if e.(Call).getStaticTarget().hasSelfParam()
    then lendsWhole(e.(CallExpr).getArgList().getArg(i + 1), place)
    else lendsWhole(e.(CallExpr).getArgList().getArg(i), place)
  )
  or
  exists(ForExpr loop, Variable item, VariableAccess read |
    loop = e and
    bindsItem(loop.getPat(), item) and
    walksWhole(loop.getIterable(), place) and
    erasesItem(unwrapped(loop.getLoopBody()), read) and
    read = item.getAnAccess()
  )
  or
  exists(MethodCallExpr each |
    each = e and
    callsForEach(each) and
    walksWhole(each.getReceiver(), place)
  |
    exists(ClosureExpr closure, Variable item, VariableAccess read |
      closure = each.getArgList().getArg(0) and
      bindsItem(closure.getParamList().getParam(0).getPat(), item) and
      erasesItem(unwrapped(closure.getClosureBody()), read) and
      read = item.getAnAccess()
    )
  )
}

/**
 * Holds if a write through `e` covers the whole of `place`.
 *
 * A pointer may have a smaller type than the place it leads into, so only a
 * borrow, whose type is that of the place, will do.
 */
private predicate writesWhole(Expr e, Expr place) {
  e.(RefExpr).isMut() and lendsWhole(e, place)
  or
  e = place and lendsParamOrItem(e)
}

/** Holds if `e` reads a variable that is itself a `&mut` borrow. */
private predicate lendsParamOrItem(VariableAccess e) {
  exists(Param p | p.getPat() = e.getVariable().getPat() | p.getTypeRepr().(RefTypeRepr).isMut())
  or
  exists(ForExpr loop | loop.getPat() = e.getVariable().getPat())
  or
  exists(ClosureExpr closure |
    closure.getParamList().getParam(0).getPat() = e.getVariable().getPat()
  )
}

/** Holds if `e` erases the whole of `item`, which a loop binds. */
private predicate erasesItem(Expr e, VariableAccess item) {
  erasesWhole(e, item) and
  // An inner loop covers an item only if that is an array in turn.
  (
    walksWhole([e.(ForExpr).getIterable(), e.(MethodCallExpr).getReceiver()], item)
    implies
    lendsArray(item)
  )
}

/**
 * Holds if `mc` calls the `for_each` of the standard library.
 *
 * Inference may miss the target, or take it for that one when the workspace
 * has another of the name.
 */
private predicate callsForEach(MethodCallExpr mc) {
  mc.getIdentifier().getText() = "for_each" and
  not exists(Function own | isWorkspaceFile(fileOf(own)) and nameOf(own) = "for_each") and
  forall(Function f | f = mc.getStaticTarget() |
    f.getCanonicalPath().regexpMatch("<?(core|alloc|std)::.*")
  )
}

/** Holds if `e` is an array, or a borrow of one. */
private predicate lendsArray(Expr e) {
  arrayTyped(e)
  or
  exists(T::RefType t | t = TI::inferType(e) |
    TI::inferType(e, TI::TypePath::singleton(t.getPositionalTypeParameter(0))) instanceof
      T::ArrayType
  )
}

/** Holds if `e` walks every item of `place`, lending each for writing. */
private predicate walksWhole(Expr e, Expr place) {
  e.(RefExpr).isMut() and lendsWhole(e, place)
  or
  exists(MethodCallExpr mc | mc = e and mc.getIdentifier().getText() = "iter_mut" |
    not isWorkspaceFile(fileOf(mc.getStaticTarget())) and
    not exists(mc.getArgList().getArg(0)) and
    lendsWhole(mc.getReceiver(), place)
  )
}

/**
 * Holds if what comes after `e` may not run.
 *
 * Any call may panic or end the process, so only an erase is let through.
 */
private predicate mayLeave(AstNode e) {
  exists(AstNode exit | exit.getParentNode*() = e and not callsErase(exit) |
    exit instanceof ReturnExpr or
    exit instanceof TryExpr or
    exit instanceof LoopExpr or
    exit instanceof WhileExpr or
    exit instanceof MacroExpr or
    exit instanceof CallExpr or
    exit instanceof MethodCallExpr
  )
}

/** Holds if `v` is given a new value, or is lent before step `i` of `list`. */
private predicate changesBefore(StmtList list, int i, Variable v) {
  exists(int j, VariableAccess use |
    use = v.getAnAccess() and
    use.getParentNode*() = list.getStatement(j) and
    j < i and
    j >= 0 and
    i in [0 .. list.getNumberOfStatements()]
  |
    exists(BinaryExpr be | be.getOperatorName() = "=" and use.getParentNode*() = be.getLhs())
    or
    exists(RefExpr r | r.isMut() and r.getExpr() = use)
  )
}

/** Holds if step `i` of `list` uses `v`, as `use`. */
private predicate usedAt(StmtList list, int i, Variable v, VariableAccess use) {
  use = v.getAnAccess() and use.getParentNode*() = elementAt(list, i)
}

/**
 * Holds if the workspace function `f` erases all that its parameter at `i`
 * lends, whenever it returns.
 *
 * The erase is a step of the body itself, and nothing before it may leave.
 */
private predicate erasesParam(Function f, int i) {
  isWorkspaceFile(fileOf(f)) and
  not f.isAsync() and
  not underCfg(f) and
  // An impl of a trait may be passed over for another.
  not exists(Impl impl | f = implItem(impl) and exists(impl.getTraitTy())) and
  not f = any(Trait t).getAssocItemList().getAnAssocItem() and
  exists(StmtList body, int step, VariableAccess read |
    body = f.getFunctionBody().getStmtList() and
    erasesWhole(stepOf(body, step), read) and
    not exists(int before | before < step and mayLeave(body.getStatement(before))) and
    not changesBefore(body, step, read.getVariable()) and
    // Whatever comes after may fill it again, unless that erases it too.
    forall(int later, VariableAccess use | usedAt(body, later, read.getVariable(), use) |
      later <= step or erasesWhole(stepOf(body, later), use)
    )
  |
    exists(Param p, TypeRepr lent |
      p = f.getParam(i) and
      p.getPat() = read.getVariable().getPat() and
      p.getTypeRepr().(RefTypeRepr).isMut() and
      lent = p.getTypeRepr().(RefTypeRepr).getTypeRepr()
    |
      lent instanceof ArrayTypeRepr or
      lent instanceof SliceTypeRepr or
      f.getGenericParamList().getATypeParam().getName().getText() =
        lent.(PathTypeRepr).getPath().getText()
    )
  )
}

/** Holds if a step of the code erases the whole of `place`. */
predicate placeErasedWhole(Expr place) { erasesWhole(_, place) }

/** Holds if a `cfg` may leave out the step at `i` of `list`, or part of it. */
private predicate gatedStep(StmtList list, int i) {
  exists(Attr a | asksCfg(a) and a.getParentNode+() = elementAt(list, i))
}

/**
 * Holds if the local `p` binds is erased whole by a step of the very block that
 * declares it, and nothing reads or fills it again.
 *
 * Only a `?` may leave in between, which another rule looks at.
 */
predicate erasedByStep(IdentPat p, Expr step) {
  exists(StmtList list, int declared, int i, VariableAccess read |
    list.getStatement(declared).(LetStmt).getPat() = p and
    step = stepOf(list, i) and
    i > declared and
    erasesWhole(step, read) and
    read.getVariable().getPat() = p and
    isWholeStorage(read) and
    not gatedStep(list, i) and
    not exists(int between, AstNode exit | exit.getParentNode*() = list.getStatement(between) |
      between > declared and
      between < i and
      (
        exit instanceof ReturnExpr or
        exit instanceof BreakExpr or
        exit instanceof ContinueExpr or
        exit instanceof AwaitExpr or
        calledName(exit) = ["exit", "abort"] or
        exit.(MacroCall).getPath().getSegment().getIdentifier().getText() =
          ["panic", "todo", "unimplemented", "unreachable"]
      )
    ) and
    not exists(int after | after > i |
      read.getVariable().getAnAccess().getParentNode*() = elementAt(list, after)
    )
  )
}

/** Gets step `i` of `body`, if nothing before it can keep it from running. */
private Expr stepBeforeExit(StmtList body, int i) {
  result = stepOf(body, i) and
  not exists(int before | before < i and mayLeave(body.getStatement(before)) |
    not erasesWhole(stepOf(body, before), _)
  )
}

/**
 * Holds if a step after `i` of `body` may fill the field `fe` again: it names
 * the field, or uses `self` whole, and does not erase it.
 */
private predicate fieldUsedAfter(StmtList body, int i, FieldExpr fe) {
  exists(int later, VariableAccess self |
    self = fe.getContainer().(VariableAccess).getVariable().getAnAccess() and
    self.getParentNode*() = elementAt(body, later) and
    i in [0 .. later - 1]
  |
    not self = any(FieldExpr other).getContainer()
    or
    exists(FieldExpr again | again.getContainer() = self and sameField(again, fe) |
      not erasesWhole(stepOf(body, later), again)
    )
  )
}

/** Holds if `a` and `b` name one field. */
private predicate sameField(FieldExpr a, FieldExpr b) {
  a.getStructField() = b.getStructField() or a.getTupleField() = b.getTupleField()
}

/**
 * Holds if the method `f` of `t` erases each field of `self`.
 *
 * A scalar beside other storage is a flag, and may stay. A type of nothing but
 * scalars must erase them all.
 */
private predicate erasesFields(TypeItem t, Function f) {
  t instanceof Struct and
  isWorkspaceFile(fileOf(t)) and
  f = implItem(any(Impl i | i.getSelf() = t)) and
  not f.isAsync() and
  not underCfg(f) and
  exists(erasedField(f)) and
  forall(TypeRepr field | field = storedFieldType(t) |
    field = erasedField(f)
    or
    scalarRepr(field) and
    exists(TypeRepr other | other = storedFieldType(t) and not scalarRepr(other))
  )
}

/** Gets the type written for a field of `t`, unless it holds nothing. */
private TypeRepr storedFieldType(TypeItem t) {
  result = writtenFieldType(t) and
  not exists(FieldTypeRepr tr | tr.spells(result) and holdsNothing(tr))
}

/** Gets the type written for a field of `self` that `f` erases whole. */
private TypeRepr erasedField(Function f) {
  exists(StmtList body, int i, FieldExpr fe, VariableAccess self |
    body = f.getFunctionBody().getStmtList() and
    erasesWhole(stepBeforeExit(body, i), fe) and
    not fieldUsedAfter(body, i, fe) and
    fe.getContainer() = self and
    self.getVariable().getSelfParam() = f.getSelfParam() and
    result = [fe.getStructField().getTypeRepr(), fe.getTupleField().getTypeRepr()] and
    (isWholeStorage(fe) or scalarTyped(fe))
  )
}

/**
 * Holds if the `drop` method `d` of `t` erases each field of `self`, or starts
 * by calling a method of `t` that does.
 */
predicate dropErasesWhole(TypeItem t, Function d) {
  d = methodOf(t, "core::ops::drop::Drop", "drop") and
  not underCfg(d) and
  (
    erasesFields(t, d)
    or
    exists(Call c, Function own, VariableAccess self |
      c = stepOf(d.getFunctionBody().getStmtList(), 0) and
      own = c.getStaticTarget() and
      erasesFields(t, own) and
      not exists(Impl i | own = implItem(i) and exists(i.getTraitTy())) and
      self.getVariable().getSelfParam() = d.getSelfParam() and
      not exists(int later | later > 0 |
        usedAt(d.getFunctionBody().getStmtList(), later, self.getVariable(), _)
      )
    |
      c.(MethodCallExpr).getReceiver() = self or
      c.(CallExpr).getArgList().getArg(0) = self
    )
    or
    exists(Call c | c = stepOf(d.getFunctionBody().getStmtList(), 0) |
      c.getStaticTarget().getCanonicalPath() = "zeroize::zeroize_flat_type" and
      c.(CallExpr).getArgList().getArg(0).(VariableAccess).getVariable().getSelfParam() =
        d.getSelfParam()
    )
  )
}
