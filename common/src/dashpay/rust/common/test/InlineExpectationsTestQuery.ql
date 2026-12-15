/**
 * Copyright (c) 2026-present, The Dash Core developers
 * SPDX-License-Identifier: MIT
 * See the accompanying file LICENSE or https://opensource.org/license/MIT
 *
 * @description rust-all's `utils/test/InlineExpectationsTestQuery.ql`, which
 *              only compiles inside a checkout of github/codeql.
 * @kind test-postprocess
 */

private import codeql.util.test.InlineExpectationsTest as T
private import utils.test.internal.InlineExpectationsTestImpl
private import dashpay.rust.common.test.InlineExpectations
import T::TestPostProcessing
import T::TestPostProcessing::Make<Impl, PostProcessingInput>
