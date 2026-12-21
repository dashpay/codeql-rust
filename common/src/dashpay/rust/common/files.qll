/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description Location and file helpers.
 */

import rust

/** Gets the start line of `n`. */
pragma[inline]
int startLine(Locatable n) { result = n.getLocation().getStartLine() }

/** Gets the end line of `n`. */
pragma[inline]
int endLine(Locatable n) { result = n.getLocation().getEndLine() }

/** Gets the file containing `n`. */
pragma[inline]
File fileOf(Locatable n) { result = n.getLocation().getFile() }

/** Materialises the path of `f` relative to the source root. */
pragma[nomagic]
predicate fileRelPath(File f, string relPath) { relPath = f.getRelativePath() }

/** Holds if `f` belongs to a crate in this workspace. */
predicate isWorkspaceFile(File f) { fileRelPath(f, _) }
