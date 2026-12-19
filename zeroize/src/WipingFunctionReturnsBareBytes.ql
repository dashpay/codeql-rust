/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/wiping-function-returns-bare-bytes
 * @name Wiping function returns bare bytes
 * @description A function that wipes its secret must not hand it back in a type that does not.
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
  exists(string retType | Secrets::leakedWipedBytes(e, retType) |
    message = fmt("wiping function returns bare {0}", retType)
  ) and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/wiping-function-returns-bare-bytes")
select e, message
