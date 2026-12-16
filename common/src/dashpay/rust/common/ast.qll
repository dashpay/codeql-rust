/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description AST node accessors and navigation.
 */

import dashpay.rust.common.files
import rust
private import codeql.rust.frameworks.stdlib.Builtins as Builtins
private import codeql.rust.internal.typeinference.Type as T
private import codeql.rust.internal.typeinference.TypeInference as TI
private import codeql.rust.internal.typeinference.TypeMention

/**
 * An item that carries a name.
 */
class Named extends Item {
  Named() {
    this instanceof TypeItem or
    this instanceof Function or
    this instanceof Trait or
    this instanceof Module or
    this instanceof TypeAlias
  }

  /** Gets this item's name. */
  string getNameText() {
    result = this.(TypeItem).getName().getText() or
    result = this.(Function).getName().getText() or
    result = this.(Trait).getName().getText() or
    result = this.(Module).getName().getText() or
    result = this.(TypeAlias).getName().getText()
  }
}

/** Gets the name of `n`. */
string nameOf(Named n) { result = n.getNameText() }

/** Holds if `i` was produced by a macro expansion. */
predicate isMacroGenerated(Item i) { exists(MacroItems m | i = m.getItem(_)) }

/**
 * Holds if `v` is a bare `pub`. A scoped `pub(crate)` or `pub(super)` carries
 * a path while bare `pub` does not.
 */
predicate isBarePublic(Visibility v) { not exists(v.getPath()) }

/** Gets the identifier of `p`'s final segment, e.g. `c` for `a::b::c`. */
string pathName(Path p) { result = p.getSegment().getIdentifier().getText() }

/** Gets the identifier of `p`'s qualifier, e.g. `b` for `a::b::c`. */
string pathQualifierName(Path p) { result = pathName(p.getQualifier()) }

/** Gets the path `c` calls, e.g. `a::b::c` for `a::b::c(x)`. */
Path calledPath(CallExpr c) { result = c.getFunction().(PathExpr).getPath() }

/** Gets the identifier of the path `c` calls, e.g. `c` for `a::b::c(x)`. */
string calledName(CallExpr c) { result = pathName(calledPath(c)) }

/** A place in the type a field is written with: the type itself, or a part. */
private newtype TFieldTypeRepr =
  TFieldTypeReprAt(TypeRepr tr, TI::TypePath path) {
    tr = writtenFieldType(_) and
    (path.isEmpty() or exists(tr.(TypeMention).getTypeAt(path)))
  }

/**
 * The type a field is written with, or a part of one, such as an argument.
 *
 * It is read through the type layer, which puts the arguments of an alias
 * where its body uses them.
 */
class FieldTypeRepr extends TFieldTypeRepr {
  private TypeRepr tr;
  private TI::TypePath path;

  FieldTypeRepr() { this = TFieldTypeReprAt(tr, path) }

  /** Holds if this is the whole of what `repr` spells. */
  predicate spells(TypeRepr repr) { repr = tr and path.isEmpty() }

  /** Gets the type this stands for, without its arguments. */
  private T::Type getType() { result = tr.(TypeMention).getTypeAt(path) }

  /** Gets the type item this names. */
  TypeItem getItem() { result = this.getType().(T::DataType).getTypeItem() }

  /** Holds if this is a reference or a pointer, which owns nothing. */
  predicate isBorrow() {
    this.getType() instanceof T::RefType or this.getType() instanceof T::PtrType
  }

  /** Gets an argument, a tuple field or the element of this type. */
  FieldTypeRepr getAnArgument() {
    exists(this.getItem()) and
    exists(TI::TypePath inner | result = TFieldTypeReprAt(tr, inner) and inner.isSnoc(path, _))
  }

  /** Gets a textual representation of this type. */
  string toString() { result = tr.toString() + " at " + path }
}

/** Gets the type a field of `t` is written with, to read through aliases. */
FieldTypeRepr fieldTypeRepr(TypeItem t) { result.spells(writtenFieldType(t)) }

/**
 * Gets a type `tr` carries by value, as a type argument, a tuple field or an
 * array element. `PhantomData` carries no value, and a reference owns nothing.
 */
FieldTypeRepr carriedRepr(FieldTypeRepr tr) {
  result = tr.getAnArgument() and
  not tr.isBorrow() and
  not tr.getItem().(Addressable).getCanonicalPath() = "core::marker::PhantomData"
}

/** Gets the type `tr` borrows. */
FieldTypeRepr borrowedRepr(FieldTypeRepr tr) { tr.isBorrow() and result = tr.getAnArgument() }

/** Gets a type item `tr` mentions, at any depth and through borrows. */
TypeItem mentionedItem(FieldTypeRepr tr) {
  result = tr.getItem()
  or
  result = mentionedItem([carriedRepr(tr), borrowedRepr(tr)])
}

/**
 * Holds if `tr` is a `()`, a `PhantomData`, or the allocator or the hasher that
 * a container takes by default.
 */
predicate holdsNothing(FieldTypeRepr tr) {
  tr.getItem() instanceof Builtins::TupleType and not exists(tr.getAnArgument())
  or
  tr.getItem().(Addressable).getCanonicalPath() =
    ["core::marker::PhantomData", "alloc::alloc::Global", "std::hash::random::RandomState"]
}

/** Gets the type item `tr` names, resolved through the type layer. */
TypeItem namedTypeItem(TypeRepr tr) {
  result = tr.(TypeMention).getType().(T::DataType).getTypeItem()
}

/** Gets the trait `i` implements, resolved through the type layer. */
Trait implTrait(Impl i) {
  result = i.getTraitTy().(TypeMention).getType().(T::TraitType).getTrait()
}

/** Gets the declared type of a field of `t`, including enum variant fields. */
TypeRepr writtenFieldType(TypeItem t) {
  result = t.(Struct).getFieldList().(StructFieldList).getAField().getTypeRepr()
  or
  result = t.(Struct).getFieldList().(TupleFieldList).getField(_).getTypeRepr()
  or
  result = t.(Union).getStructFieldList().getAField().getTypeRepr()
  or
  exists(Variant v |
    v = t.(Enum).getVariantList().getAVariant() and
    (
      result = v.getFieldList().(StructFieldList).getAField().getTypeRepr() or
      result = v.getFieldList().(TupleFieldList).getField(_).getTypeRepr()
    )
  )
}

/**
 * Gets the struct declaring the field `fe` reads, with `fr` its declared type.
 *
 * A declared type belongs to one field, so it identifies the owner.
 */
TypeItem fieldOwner(FieldExpr fe, TypeRepr fr) {
  fr = [fe.getStructField().getTypeRepr(), fe.getTupleField().getTypeRepr()] and
  fr = writtenFieldType(result.(Struct))
}

/** Gets the function `n` sits in, looking through any closures around it. */
Function enclosingFunction(AstNode n) {
  result = n.getEnclosingCallable()
  or
  result = enclosingFunction(n.getEnclosingCallable().(ClosureExpr))
}
