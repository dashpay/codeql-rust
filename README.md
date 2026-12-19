[![Validation status](https://img.shields.io/github/actions/workflow/status/dashpay/codeql-rust/validate.yml?branch=develop&style=flat&logo=githubactions&logoColor=white&label=develop)](https://github.com/dashpay/codeql-rust/actions/workflows/validate.yml?query=branch%3Adevelop)
[![Latest release](https://img.shields.io/github/v/tag/dashpay/codeql-rust?style=flat&logo=hackthebox&logoColor=white&label=release&color=teal)](https://github.com/dashpay/codeql-rust/releases/latest)
[![CodeQL version](https://img.shields.io/badge/dynamic/regex?url=https%3A%2F%2Fraw.githubusercontent.com%2Fdashpay%2Fcodeql-rust%2Fdevelop%2F.codeqlversion&search=%5B%5Cd.%5D%2B&style=flat&logo=github&logoColor=white&label=CodeQL&color=blue)](./.codeqlversion)
[![GitHub License](https://img.shields.io/github/license/dashpay/codeql-rust?style=flat&logo=readme&logoColor=white&color=orange)](./LICENSE)

# CodeQL Packs for Rust

> [!NOTE]
>
> These queries are built and evaluated for internal use, tested against fixed CodeQL engine and pack versions. Neither
> backwards nor forwards compatibility with CodeQL engines are guaranteed. This repository does not follow semantic
> versioning and releases are made on an ad-hoc basis. Usage is at your own discretion.


| Name | Queries |
| --- | --- |
| [`dashpay/codeql-rust-zeroize`](./zeroize/src) | Secrets that outlive their use or escape wiping |
| [`dashpay/codeql-rust-subtle`](./subtle/src) | Secrets compared in variable time |

## Usage

These queries don't assume which of your types are secret, they have to be listed in a model pack of your own. **Without
one, most findings will be missed.**

1. Copy the template and the data model into your repository. Take both from the release you're using, as the data model
   on `develop` may not work with a released pack.

   ```sh
   RELEASE=20261215.0.0
   SOURCE="https://raw.githubusercontent.com/dashpay/codeql-rust/${RELEASE}"
   POLICY=.github/codeql/extensions/codeql-rust-policy

   mkdir -p "${POLICY}"
   curl -fo "${POLICY}/qlpack.yml" "${SOURCE}/template/qlpack.yml"
   curl -fo "${POLICY}/policy.model.yml" "${SOURCE}/common/src/ext/defaults.model.yml"
   ```

2. Fill in `policy.model.yml`, starting with `secretTypes`. Types are named by their full path. For more information,
   see [`defaults.model.yml`](./common/src/ext/defaults.model.yml).

   ```yaml
   - addsTo:
       pack: dashpay/codeql-rust-common
       extensible: secretTypes
     data:
       - ["wallet::keys::SigningKey"]
   ```

   Every path is written in full, starting with its crate. A scope is a function, a module or a crate, and stands for
   every function in it. `constantTimeTargets` also takes a type, for its methods. An item is a function or a type.

   | Extensible            | Columns         | Meaning                                                           |
   | --------------------- | --------------- | ----------------------------------------------------------------- |
   | `secretTypes`         | type            | Its values are secret.                                            |
   | `secretParameters`    | scope, variable | Each variable of that name in the scope is secret.                |
   | `secretValues`        | function        | What it returns is secret.                                        |
   | `constantTimeTargets` | scope           | Its functions, and those they call, run in constant time.         |
   | `ignoreLeak`          | item, query id  | What the query finds in the item is ignored. `""` stands for all. |
   | `ignoreSinks`         | function, local | The local was audited by hand.                                    |

   A `secretParameters` row marks parameters and locals alike, one that shadows another too, for the rules of both
   packs.

   A dependency type erases itself on drop without a row if it implements `ZeroizeOnDrop`, or if one derive gives it
   both `Zeroize` and `Drop`. A marker that asks the same of what the type holds, as `Option`'s does, is not taken as
   one. A type that erases in a hand-written `Drop` and has no marker needs an `erasingTypes` row. A dependency type
   that derefs to a slice is raw storage without a row.

   A row that names nothing is reported by `UnresolvedModelRow` and `UnmatchedPathRow`. So is a row that names a
   function where its hook takes a type, or a type where it takes a function, in the workspace or in a dependency. Both
   packs ship them, so running both reports such a row twice.

3. Optionally, run [`gen_srclines.py`](./contrib/gen_srclines.py) from the same release before each analysis. CodeQL
   doesn't record the contents of `#[cfg(..)]` and `#[cfg_attr(..)]`, which this compensates for by preprocessing your
   sources. This may require additional integration with your lint/CI workflow.

   ```sh
   python3 gen_srclines.py .github/codeql/extensions/codeql-rust-srclines
   ```

### Migrating from `20261215.0.0`

A row for an extensible that is gone fails the analysis. Rewrite such rows as follows.

- `constantTimeCrates`: a `constantTimeTargets` row that names the crate.
- `secretVariables`: a `secretParameters` row that names the crate, or a narrower scope, and the variable.
- `secretValues` for a type: a `secretTypes` row, which puts the type under the `zeroize` rules too.
  `UnresolvedModelRow` reports a row left behind.
- `ignoreLeak`: a second column with the query id, or `""` for every query.
- `ignoreLeak` for `rust/subtle/secret-test-stops-early` or `rust/zeroize/wiping-function-returns-bare-bytes`: the
  id of `SecretComparedWithEq` or `SecretReturnedAsBareBytes`, which report what those did. `UnresolvedModelRow` reports
  a row left behind, which ignores nothing.
- `allowCopyableTypes`: none. A dependency's derived `Copy` is seen, but not one under `cfg_attr`, so a value of such a
  type handed to a wiper by value counts as moved.

### GitHub Actions

Model packs in `.github/codeql/extensions` are picked up automatically, query packs must be specified explicitly. Use
the CodeQL version that the release was tested with.

```yaml
- uses: github/codeql-action/init@v4
  with:
    languages: rust
    packs: dashpay/codeql-rust-zeroize@20261215.0.0,dashpay/codeql-rust-subtle@20261215.0.0
    tools: https://github.com/github/codeql-action/releases/download/codeql-bundle-v2.27.0/codeql-bundle-linux64.tar.gz
- uses: github/codeql-action/analyze@v4
```

### Command line

Model packs have to be specified explicitly, each with its own flag. Drop the last flag if preprocessing was skipped.

```sh
codeql pack download dashpay/codeql-rust-{zeroize,subtle}@20261215.0.0
codeql database create db --language=rust
codeql database analyze db dashpay/codeql-rust-{zeroize,subtle}@20261215.0.0 \
  --format=sarif-latest --output=results.sarif \
  --additional-packs=.github/codeql/extensions \
  --model-packs=local/codeql-rust-policy \
  --model-packs=local/rust-source-lines
```

## License

See the accompanying file [LICENSE](./LICENSE) or <https://opensource.org/license/MIT>.
