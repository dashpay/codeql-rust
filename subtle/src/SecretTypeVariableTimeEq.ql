/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/subtle/secret-type-variable-time-eq
 * @name Secret type compares or orders in variable time
 * @description A secret type must decide equality and order in constant time.
 * @kind problem
 * @precision medium
 * @security-severity 5.9
 * @problem.severity error
 * @tags security
 *       external/cwe/cwe-208
 */

import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  (
    Secrets::variableTimeSecretEq(e) and message = "secret type compares in variable time"
    or
    Secrets::variableTimeSecretOrd(e) and message = "secret type orders in variable time"
  ) and
  not Secrets::ignoreLeakAt(e, "rust/subtle/secret-type-variable-time-eq")
select e, message
