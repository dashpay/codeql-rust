/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/unsound-flat-wipe
 * @name Unsound zeroize_flat_type
 * @description zeroize_flat_type is only sound erasing a plain-data struct from its own Drop.
 * @kind problem
 * @precision high
 * @security-severity 5.0
 * @problem.severity error
 * @tags security
 *       external/cwe/cwe-758
 */

import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  unsoundFlatWipe(e) and
  message = "zeroize_flat_type outside a plain-data struct's Drop may leave an invalid value" and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/unsound-flat-wipe")
select e, message
