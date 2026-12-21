/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/secret-copied-out-of-zeroizing
 * @name Secret copied out of Zeroizing
 * @description Copying a value out of Zeroizing leaves a copy that is never erased.
 * @kind problem
 * @precision high
 * @security-severity 5.5
 * @problem.severity error
 * @tags security
 *       external/cwe/cwe-226
 */

import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  Flow::copiedOutEscape(e) and
  message = "secret material is copied out of `Zeroizing` by value" and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/secret-copied-out-of-zeroizing")
select e, message
