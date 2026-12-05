# 07 — Release builds and binary size

This chapter shrinks the **binaries you ship**. It barely changes the size of `target/`, and it makes release
builds slower. Do not confuse it with the dev-profile work in [02](02-debug-info.md).

```toml
[profile.release]
lto = "thin"
codegen-units = 1
strip = "symbols"
# panic = "abort"
```

## Measured

Same workspace, cold `cargo build --workspace --release`, with those four lines set (including
`panic = "abort"`) against the defaults:

| | Default release | Slim release |
|---|---|---|
| `hush` (CLI) | 10.9 MB | **1.6 MB** (−85%) |
| `hushd` (daemon) | 24.1 MB | **15.8 MB** (−35%) |
| whole `target/` | 1034 MB | 1038 MB |
| build time | 332 s | 362 s |

Two things to notice. The binaries shrink a lot, but **`target/` does not**, because the intermediates are the
same size and the stripped binary is a tiny part of the directory. And the build gets slower, since
`codegen-units = 1` and LTO trade compile time for fewer, smaller functions.

## The knobs

| Setting | Effect | Cost |
|---|---|---|
| `strip = "symbols"` (or `"debuginfo"`) | removes symbols from the output binary | none at runtime; backtraces show addresses, not names |
| `lto = "thin"` / `true` | cross-crate inlining and dead-code removal | slower builds; `true` (fat) is slowest |
| `codegen-units = 1` | better optimisation across the crate | no parallel codegen, slower builds |
| `panic = "abort"` | removes unwinding tables and landing pads | `catch_unwind` and tests that expect panics stop working; destructors do not run on panic |
| `opt-level = "s"` / `"z"` | optimise for size | slower code; measure before adopting |

`strip` is the free one. If you change only one thing, change that.

## A profile for everyday release-ish builds

Full LTO on every iteration is painful. Define a middle profile and use it for day-to-day testing of optimised
code, keeping `release` for packaging:

```toml
[profile.fast-release]
inherits = "release"
lto = false
codegen-units = 16
incremental = true
```

```bash
cargo build --profile fast-release     # output in target/fast-release/
```

Note that it is a **third** copy of the dependency graph on disk ([01](01-where-the-space-goes.md)).

## Dependencies that bring the weight

If a binary is large for its job, look at what is in it before tuning flags:

```bash
cargo bloat --release --crates | head -20     # size per crate       (cargo install cargo-bloat)
cargo bloat --release -n 20                   # largest functions
```

A crypto or networking stack can dominate; `cargo tree -e features -i <crate>` shows why a feature is on.
See [06](06-dependencies.md).
