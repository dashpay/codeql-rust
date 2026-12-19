/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/subtle/secret-test-stops-early
 * @name Secret type test stops early
 * @description A test on a secret type must not use an adapter that stops at the first deciding byte.
 * @kind problem
 * @precision high
 * @problem.severity error
 * @tags security
 */

import dashpay.rust.common.fmt
import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  exists(string how | Secrets::variableTimeSecretTest(e, how) |
    message = fmt("secret type test uses {0}, which stops early", how)
  ) and
  not Secrets::ignoreLeakAt(e, "rust/subtle/secret-test-stops-early")
select e, message
