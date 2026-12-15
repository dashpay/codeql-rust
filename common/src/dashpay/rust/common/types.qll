/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Reads what a type spells and what its values may hold, through
 *              the type layer.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.paths
import dashpay.rust.common.policy
import rust
private import codeql.rust.internal.typeinference.Type as T
private import codeql.rust.internal.typeinference.TypeInference as TI
private import codeql.rust.internal.typeinference.TypeMention
private import codeql.rust.frameworks.stdlib.Builtins as Builtins
private import codeql.rust.frameworks.stdlib.Stdlib

/** A primitive integer, `bool` or `char`. */
class ScalarItem extends Builtins::BuiltinType {
  ScalarItem() {
    this instanceof Builtins::IntegralType or
    this instanceof Builtins::Bool or
    this instanceof Builtins::Char
  }
}

/** The `zeroize::Zeroizing` wrapper. */
class ZeroizingStruct extends Struct {
  ZeroizingStruct() { this.getCanonicalPath() = "zeroize::Zeroizing" }
}

/**
 * Holds if `tr` spells a primitive scalar, with a valid all-zero bit pattern.
 */
predicate scalarRepr(TypeRepr tr) { namedTypeItem(tr) instanceof ScalarItem }

/** Gets the workspace struct `tr` names. */
private Struct workspaceStruct(TypeRepr tr) {
  result = namedTypeItem(tr) and isWorkspaceFile(fileOf(result))
}

/**
 * Holds if the type `tr` may hold a value for which all zeroes is invalid.
 *
 * Only scalars, arrays of scalars and workspace structs of such fields are
 * spared. An enum tag, a reference, a `Vec` or a `Box` may not survive being
 * zeroed.
 */
predicate zeroInvalidRepr(TypeRepr tr) {
  not scalarRepr(tr) and
  not tr instanceof ArrayTypeRepr and
  not exists(workspaceStruct(tr))
  or
  zeroInvalidRepr([tr.(ArrayTypeRepr).getElementTypeRepr(), writtenFieldType(workspaceStruct(tr))])
}

/**
 * Holds if `s` is a workspace struct of plain data, valid as all zeroes at any
 * depth.
 */
predicate plainDataStruct(Struct s) {
  isWorkspaceFile(fileOf(s)) and not zeroInvalidRepr(writtenFieldType(s))
}

/**
 * Holds if `tr` spells an owned byte container of shape `kind`.
 *
 * Each owns its bytes outright, so a copy handed out in one of them is erased
 * by nobody but its new holder.
 */
predicate byteContainer(TypeRepr tr, string kind) { byteContainerAt(tr, TI::TypePath::nil(), kind) }

/** Holds if `tr` spells an owned byte container of shape `kind` at `path`. */
private predicate byteContainerAt(TypeRepr tr, TI::TypePath path, string kind) {
  exists(TypeItem t | t = spelledItem(tr, path) |
    t instanceof StringStruct and kind = "String"
    or
    // Elements other than bytes erase themselves through their own types.
    (
      t instanceof Builtins::ArrayType and kind = "[u8; N]"
      or
      t instanceof Vec and kind = "Vec"
    ) and
    spelledItem(tr, path.append(argPath(t, 0))) instanceof Builtins::U8
  )
}

/** Gets the type item `tr` spells at `path`, looking through aliases. */
private TypeItem spelledItem(TypeRepr tr, TI::TypePath path) {
  result = tr.(TypeMention).getTypeAt(path).(T::DataType).getTypeItem()
}

/** Gets the path from `t` to its type argument at `i`. */
private TI::TypePath argPath(TypeItem t, int i) {
  result =
    TI::TypePath::singleton(any(T::DataType d | d.getTypeItem() = t).getPositionalTypeParameter(i))
}

/** Gets a path into `tr` that only `Option`, `Result` and tuples lie above. */
private TI::TypePath payloadPath(TypeRepr tr) {
  exists(spelledItem(tr, result)) and result.isEmpty()
  or
  exists(TI::TypePath outer, TypeItem t |
    outer = payloadPath(tr) and
    t = spelledItem(tr, outer) and
    (
      (t instanceof OptionEnum or t instanceof ResultEnum) and
      result = outer.append(argPath(t, 0))
      or
      t instanceof Builtins::TupleType and result = outer.append(argPath(t, _))
    )
  )
}

/**
 * Holds if `tr` hands back owned bytes that nothing will erase.
 *
 * An `Option`, a `Result` or a tuple carries its payload to the caller as bare
 * as a plain return would, so the wrapper is looked through.
 */
predicate bareCarrier(TypeRepr tr) { byteContainerAt(tr, payloadPath(tr), _) }

/**
 * Holds if `tr` hands back only numbers, or an iterator that drops what it
 * holds.
 *
 * An `Option`, a `Result` or a tuple is judged by what it carries.
 */
predicate carriesNoStorage(TypeRepr tr) {
  exists(payloadPath(tr)) and
  forall(TI::TypePath path | path = payloadPath(tr) and not carrierAt(tr, path) |
    spelledItem(tr, path) instanceof ScalarItem or
    nameOf(spelledItem(tr, path)) = "IntoIter" or
    tr.(TypeMention).getTypeAt(path) instanceof T::UnitType
  )
}

/** Holds if `tr` has an `Option`, a `Result` or a tuple at `path`. */
private predicate carrierAt(TypeRepr tr, TI::TypePath path) {
  exists(TypeItem t | t = spelledItem(tr, path) |
    t instanceof OptionEnum or t instanceof ResultEnum or t instanceof Builtins::TupleType
  )
}

/** Holds if `t` is put in `Zeroizing`, in a signature, a field or a local. */
predicate keptInZeroizing(TypeItem t) {
  exists(TI::TypePath path, ZeroizingStruct wrapper |
    exists(TypeRepr tr |
      wrapper = spelledItem(tr, path) and
      t = spelledItem(tr, path.append(argPath(wrapper, 0)))
    )
    or
    exists(IdentPat p |
      wrapper = inferredItemAt(p, path) and
      t = inferredItemAt(p, path.append(argPath(wrapper, 0)))
    )
  )
}

/**
 * Holds if field `i` of the tuple that `tr` hands back holds bare bytes.
 *
 * That is the outermost tuple. One inside it counts towards its field.
 */
predicate bareField(TypeRepr tr, int i) {
  exists(TI::TypePath tuple, TI::TypePath bytes, TypeItem t |
    tuple = payloadPath(tr) and
    t = spelledItem(tr, tuple) and
    t instanceof Builtins::TupleType and
    not exists(TI::TypePath outer | outer = payloadPath(tr) and outer != tuple |
      outer.isPrefixOf(tuple) and spelledItem(tr, outer) instanceof Builtins::TupleType
    ) and
    bytes = payloadPath(tr) and
    tuple.append(argPath(t, i)).isPrefixOf(bytes) and
    byteContainerAt(tr, bytes, _)
  )
}

/** Gets the type item `n` resolves to at `path` into its type arguments. */
private TypeItem inferredItemAt(AstNode n, TI::TypePath path) {
  result = TI::inferType(n, path).(T::DataType).getTypeItem()
}

/** Gets the type item `n` resolves to, if it resolves to a nominal type. */
TypeItem inferredItem(AstNode n) { result = inferredItemAt(n, TI::TypePath::nil()) }

/** Gets the type item `n` resolves to, or the one it borrows by a reference. */
TypeItem borrowedItem(AstNode n) {
  result = inferredItem(n)
  or
  result =
    inferredItemAt(n,
      TI::TypePath::singleton(TI::inferType(n).(T::RefType).getPositionalTypeParameter(0)))
}

/**
 * Holds if `n` resolves to a scalar or `()`, which have no storage worth
 * wiping.
 */
predicate scalarTyped(AstNode n) {
  inferredItem(n) instanceof ScalarItem or TI::inferType(n) instanceof T::UnitType
}

/** Holds if `n` resolves to an array, which copies on assignment. */
predicate arrayTyped(AstNode n) { TI::inferType(n) instanceof T::ArrayType }

/**
 * Holds if `n` resolves to a reference, pointer or slice, which owns no
 * storage.
 */
predicate borrowTyped(AstNode n) {
  exists(T::Type t | t = TI::inferType(n) |
    t instanceof T::RefType or t instanceof T::PtrType or t instanceof T::SliceType
  )
}

/**
 * Holds if the dependency type at `path` is `Copy`.
 *
 * The extractor leaves dependency derives unexpanded. Rows live in
 * `defaults.model.yml`.
 */
extensible predicate allowCopyableTypes(string path);

/** A path an `allowCopyableTypes` row names. */
private class CopyableType extends ModelPath {
  CopyableType() { allowCopyableTypes(this) }
}

/**
 * Holds if the type of `n` at `path` is known not to be `Copy`.
 *
 * A dependency's type is not, as its derives are not seen.
 */
private predicate neverCopies(AstNode n, TI::TypePath path) {
  exists(TypeItem t | t = inferredItemAt(n, path) |
    t instanceof Vec
    or
    t instanceof StringStruct
    or
    t instanceof BoxStruct
    or
    t instanceof ZeroizingStruct
    or
    isWorkspaceFile(fileOf(t)) and not hasTrait(t, "Copy")
    or
    (
      t instanceof Builtins::ArrayType or
      t instanceof Builtins::TupleType or
      t instanceof OptionEnum
    ) and
    neverCopies(n, path.append(argPath(t, _)))
  )
}

/** Holds if `n` resolves at `path` to a `Copy` type. */
private predicate copyTypedAt(AstNode n, TI::TypePath path) {
  exists(TypeItem t | t = inferredItemAt(n, path) |
    t instanceof Builtins::ArrayType and
    not neverCopies(n, path.append(argPath(t, 0)))
    or
    // An `Option` copies only when its payload does.
    t instanceof OptionEnum and copyTypedAt(n, path.append(argPath(t, 0)))
    or
    not (t instanceof OptionEnum or t instanceof Builtins::ArrayType) and
    hasTrait(t, "Copy")
    or
    t = itemOf(any(CopyableType p))
  )
}

/**
 * Holds if `n` resolves to a `Copy` type, so moving it leaves the original
 * behind.
 */
predicate copyTyped(AstNode n) { copyTypedAt(n, TI::TypePath::nil()) }
