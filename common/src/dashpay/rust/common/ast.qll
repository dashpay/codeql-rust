/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description AST node accessors and navigation.
 */

import dashpay.rust.common.files
import rust
private import codeql.rust.internal.typeinference.Type as T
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

/** Gets the head identifier of `tr`, e.g. `Vec` for `Vec<u8>`. */
string typeHead(TypeRepr tr) { result = pathName(tr.(PathTypeRepr).getPath()) }

/** Gets the first type argument of `tr`, e.g. `T` for `Option<T>`. */
TypeRepr firstTypeArg(TypeRepr tr) {
  result =
    tr.(PathTypeRepr)
        .getPath()
        .getSegment()
        .getGenericArgList()
        .getGenericArg(0)
        .(TypeArg)
        .getTypeRepr()
}

/**
 * Gets a type `tr` carries by value, as a type argument, a tuple field or an
 * array element. `PhantomData` carries no value, and a reference owns nothing.
 */
TypeRepr carriedRepr(TypeRepr tr) {
  result = tr.(ArrayTypeRepr).getElementTypeRepr()
  or
  result = tr.(TupleTypeRepr).getAField()
  or
  not typeHead(tr) = "PhantomData" and
  result =
    tr.(PathTypeRepr)
        .getPath()
        .getSegment()
        .getGenericArgList()
        .getAGenericArg()
        .(TypeArg)
        .getTypeRepr()
}

/**
 * Gets a type item `tr` mentions, at its head, inside a reference or an
 * array, or as a type argument.
 *
 * `PhantomData` holds no value of its argument, so it is not looked into.
 */
TypeItem mentionedItem(TypeRepr tr) {
  result = namedTypeItem(tr)
  or
  result = mentionedItem(tr.(ArrayTypeRepr).getElementTypeRepr())
  or
  result = mentionedItem(tr.(RefTypeRepr).getTypeRepr())
  or
  result = mentionedItem(tr.(TupleTypeRepr).getAField())
  or
  not typeHead(tr) = "PhantomData" and
  result =
    mentionedItem(tr.(PathTypeRepr)
          .getPath()
          .getSegment()
          .getGenericArgList()
          .getAGenericArg()
          .(TypeArg)
          .getTypeRepr())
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
TypeRepr fieldTypeRepr(TypeItem t) {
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
  fr = fieldTypeRepr(result.(Struct))
}
