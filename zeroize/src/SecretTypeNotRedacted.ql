/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/secret-type-not-redacted
 * @name Secret type is not redacted
 * @description A secret type must not print its contents through Debug or Display.
 * @kind problem
 * @precision medium
 * @security-severity 6.5
 * @problem.severity error
 * @tags security
 *       external/cwe/cwe-532
 */

import dashpay.rust.common.fmt
import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  exists(string cause | Secrets::unredactedSecret(e, cause) |
    message = fmt("secret type {0}", cause)
  ) and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/secret-type-not-redacted")
select e, message
