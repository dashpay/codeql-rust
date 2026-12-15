/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/subtle/secret-decides-control
 * @name Secret decides a branch, a loop or an index
 * @description In a crate that owns arithmetic on secrets, secret material must
 *              decide no branch, loop bound or index.
 * @kind problem
 * @precision high
 * @problem.severity error
 * @tags security
 */

import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  Flow::secretControlEscape(e) and
  message = "secret material decides a branch, a loop or an index" and
  not Secrets::ignoreLeakAt(e)
select e, message
