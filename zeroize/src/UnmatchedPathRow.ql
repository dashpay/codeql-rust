/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/unmatched-path-row
 * @name Path row matches no file or every file
 * @description An `ignorePaths` row must match some of the workspace's files,
 *              not none or all.
 * @kind problem
 * @precision high
 * @problem.severity warning
 * @tags maintainability
 */

import dashpay.rust.common.secret.rows
import rust

from SourceFile e, string message
where unmatchedPathRow(e, message)
select e, message
