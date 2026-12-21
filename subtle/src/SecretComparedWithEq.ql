/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/subtle/secret-compared-with-eq
 * @name Secret compared or searched in variable time
 * @description Secret material must not be compared with an operator, or
 *              searched with an adapter, that stops early.
 * @kind problem
 * @precision high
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
    Flow::variableTimeCompareEscape(e) and
    message = "secret material is compared with `==` or `!=`, which stops early"
    or
    Flow::variableTimeSearchEscape(e) and
    message = "secret material is searched by an adapter that stops early"
  ) and
  not Secrets::ignoreLeakAt(e, "rust/subtle/secret-compared-with-eq")
select e, message
