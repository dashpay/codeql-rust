/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description The secret handling policy and the predicates the zeroize and
 *              subtle rules report on.
 */

import dashpay.rust.common.ast
import dashpay.rust.common.crates
import dashpay.rust.common.filters
import dashpay.rust.common.policy
import dashpay.rust.common.secret
import dashpay.rust.common.secret.dataflow
import dashpay.rust.common.traits
import dashpay.rust.common.types
import rust

/** The secret handling policy of this workspace. */
module Policy implements SecretPolicySig {
  predicate declaredSecret(TypeItem t) { isSecretType(t) }

  predicate enforcedFile(File f) { isWorkspaceFile(f) }

  string unitOf(File f) { result = crateOf(f) }
}

module Secrets = Secret<Policy>;

module Flow = SecretFlow<Policy>;

/**
 * Holds if `t` is a secret on growable storage.
 *
 * That storage can reallocate mid-write and strand a copy that the erase never
 * reaches.
 */
predicate growableSecret(TypeItem t) {
  Secrets::enforcedSecretType(t) and
  growableType(fieldTypeRepr(t))
}

/**
 * Holds if `c` calls `zeroize_flat_type` outside the one place it is sound.
 *
 * The callee needs all zeroes to be a valid value of the target. That only
 * holds for a workspace struct of plain data erased as `self` from its own
 * `Drop`. Anything else may leave an invalid value, however briefly.
 */
predicate unsoundFlatWipe(CallExpr c) {
  isWorkspaceFile(fileOf(c)) and
  not isTestCode(c) and
  (
    c.(Call).getStaticTarget().getCanonicalPath() = "zeroize::zeroize_flat_type"
    or
    // Left unresolved, the name keeps it reported.
    not exists(c.(Call).getStaticTarget()) and calledName(c) = "zeroize_flat_type"
  ) and
  not exists(Function drop |
    drop = methodOf(any(Struct s | plainDataStruct(s)), "core::ops::drop::Drop", "drop")
  |
    c.getEnclosingCallable() = drop and
    c.getArgList().getArg(0).(VariableAccess).getVariable().getSelfParam() = drop.getSelfParam()
  )
}
