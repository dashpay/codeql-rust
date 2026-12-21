/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/subtle/secret-decides-control
 * @name Secret decides a branch, a loop, an index or a division
 * @description In code that must run in constant time, secret material must
 *              decide no branch, loop bound, index or division.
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
  Flow::secretControlEscape(e) and
  message = "secret material decides a branch, a loop, an index or a division" and
  not Secrets::ignoreLeakAt(e, "rust/subtle/secret-decides-control")
select e, message
