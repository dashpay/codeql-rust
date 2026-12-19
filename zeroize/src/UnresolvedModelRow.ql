/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @id rust/zeroize/unresolved-model-row
 * @name Model row names no item
 * @description A data extension row of the secret rules that names a module
 *              of the workspace must name an item that exists in it.
 * @kind problem
 * @precision high
 * @problem.severity error
 * @tags maintainability
 */

import dashpay.rust.common.secret.rows
import rust

from Locatable e, string message
where unresolvedRow(e, message)
select e, message
