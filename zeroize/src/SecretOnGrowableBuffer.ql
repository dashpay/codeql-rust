/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/secret-on-growable-buffer
 * @name Secret type on a growable buffer
 * @description A growable buffer can reallocate and strand a copy that the erase never reaches.
 * @kind problem
 * @precision medium
 * @security-severity 5.5
 * @problem.severity error
 * @tags security
 *       external/cwe/cwe-244
 */

import dashpay.rust.common.secret.rules
import rust

from Locatable e, string message
where
  growableSecret(e) and
  message = "secret type is backed by a growable buffer" and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/secret-on-growable-buffer")
select e, message
