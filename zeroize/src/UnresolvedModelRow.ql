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

import dashpay.rust.common.fmt
import dashpay.rust.common.paths
import dashpay.rust.common.secret.rules
import rust
private import codeql.rust.internal.PathResolution

/**
 * Gets where the parent of `p` is written: a crate's root file, the file a
 * `mod name;` loads, or else the parent item. Sites outside the source go.
 */
Locatable parentSite(ModelPath p) {
  exists(ItemNode parent | parent = parentOfPath(p) |
    result = parent.(Crate).getSourceFile()
    or
    fileImport(parent, result)
    or
    not parent instanceof Crate and not fileImport(parent, _) and result = parent
  ) and
  exists(result.getFile().getRelativePath())
}

from Locatable e, string message
where
  exists(ModelPath p | danglingRow(p) |
    e = parentSite(p) and message = fmt("model row `{0}` names no item", p)
  )
select e, message
