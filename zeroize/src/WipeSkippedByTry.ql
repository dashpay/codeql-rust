/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/wipe-skipped-by-try
 * @name Wipe skipped by `?`
 * @description An early return through `?` must not skip the erase of a secret.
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
  Secrets::skippedWipe(_, e) and
  message = "secret material is held past a `?` that skips its wipe" and
  not Secrets::ignoreLeakAt(e, "rust/zeroize/wipe-skipped-by-try")
select e, message
