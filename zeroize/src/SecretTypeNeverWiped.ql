/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/secret-type-never-wiped
 * @name Secret type is never wiped
 * @description A secret type must erase its storage on drop.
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
  Secrets::unwipedSecret(e) and
  message = "secret type is never wiped" and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/secret-type-never-wiped")
select e, message
