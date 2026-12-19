/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/subtle/secret-compared-with-eq
 * @name Secret compared with == or !=
 * @description Secret material must not be compared with an operator that stops early.
 * @kind problem
 * @precision high
 * @problem.severity error
 * @tags security
 */

import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  Flow::variableTimeCompareEscape(e) and
  message = "secret material is compared with `==` or `!=`, which stops early" and
  not Secrets::ignoreLeakAt(e, "rust/subtle/secret-compared-with-eq")
select e, message
