/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/secret-returned-as-bare-bytes
 * @name Secret returned as bare bytes
 * @description Secret material must not leave a function in a type that does not erase it.
 * @kind problem
 * @precision high
 * @problem.severity error
 * @tags security
 */

import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  Flow::bareReturnEscape(e) and
  message = "secret material is returned as bare bytes" and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/secret-returned-as-bare-bytes")
select e, message
