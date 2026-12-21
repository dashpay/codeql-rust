/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/secret-in-unwiped-local
 * @name Secret held in a local that never wipes
 * @description Secret material must not rest in a local that is never erased.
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
  (Secrets::keptDependencySecret(e) or Flow::unwipedLocalEscape(e)) and
  message = "secret material is held in a local that never wipes" and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/secret-in-unwiped-local")
select e, message
