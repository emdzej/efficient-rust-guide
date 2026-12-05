# 02 — Debug info and profiles

This is the biggest single saving, and it needs two lines of `Cargo.toml`.

## What the settings do

`debug` in a profile controls how much DWARF debug information rustc emits.

| Value | Meaning | Debugger | Backtrace file:line |
|---|---|---|---|
| `true` / `2` / `"full"` | everything (the **default for dev and test**) | full | yes |
| `1` / `"limited"` | line tables plus basic type info | basic | yes |
| `"line-tables-only"` | line numbers only | no locals, no types | yes |
| `false` / `0` / `"none"` | nothing | none | symbol names only |

For most Rust work, `line-tables-only` keeps panics and `RUST_BACKTRACE` readable and drops most of the weight.
Set it for your own crates, and `false` for dependencies, which you almost never step through:

```toml
[profile.dev]
debug = "line-tables-only"

[profile.dev.package."*"]
debug = false

[profile.test]
debug = "line-tables-only"
```

`[profile.dev.package."*"]` matches every crate in the dependency graph that is **not a workspace member**.
Your own crates keep `line-tables-only`. If you need a real debugger session for one crate, override it for
that crate only:

```toml
[profile.dev.package.my-crate]
debug = true
```

## Measured

One nine-crate workspace (async networking, SQLCipher, UniFFI), cold build into an empty target dir, cargo 1.100,
8 cores. Sizes are the whole `target/`. Times are wall clock on a busy machine, so read them as "no big change",
not as precise.

| Variant | Size | vs default | Time |
|---|---|---|---|
| `cargo build --workspace`, defaults | 3504 MB | | 142 s |
| `debug = "line-tables-only"` | 2173 MB | −38% | 157 s |
| ...and dependencies `debug = false` | 1496 MB | −57% | 147 s |
| `debug = false` everywhere | 1419 MB | −60% | 143 s |
| ...and `CARGO_INCREMENTAL=0` | 1280 MB | −63% | 139 s |
| `cargo check --workspace` | 758 MB | −78% | 139 s |
| `cargo test --no-run`, defaults | 4682 MB | | 182 s |
| `cargo test --no-run`, `debug = false` | 1720 MB | −63% | 160 s |

Things worth reading off that table:

- **Dependencies' debug info is the large middle chunk** (2173 → 1496 MB). That is the line that makes
  `[profile.dev.package."*"] debug = false` worth having.
- **Going from `line-tables-only` to nothing at all saves only about 80 MB more**, and costs you file:line in
  backtraces. Stop at `line-tables-only` for your own code.
- **Tests are the heaviest build**, because every integration test file links into its own executable carrying
  its own copy of the debug info. The test profile deserves the same settings as dev.
- **Build time does not move.** Less debug info means less data to link, but the compile itself dominates.
  Expect faster *links* of large binaries, not faster cold builds.

## Debugger caveat

With `line-tables-only` a debugger can set breakpoints by line and show the call stack, but cannot print local
variables or types. If you debug with a GUI debugger daily, either keep `debug = 1` ("limited") for your own
crates, or use `[profile.dev.package.<crate>]` overrides to switch full info on only where you are working.

## split-debuginfo

`split-debuginfo = "unpacked"` (the macOS default) or `"packed"` moves debug info out of the final binary into
side files. On Linux the default is `"off"` and changing it mostly affects **link time**, because the linker
no longer copies DWARF. It does not make `target/` meaningfully smaller, because the data still exists on disk.
Reach for it only if linking is slow and you want to keep full debug info.

## Optimising dependencies instead

```toml
[profile.dev.package."*"]
opt-level = 2
```

This is a speed setting, not a size one: dependencies compile once and then rarely rebuild, so tests that lean on
crypto, parsing or compression run much faster in dev. It does make the first build slower. Mentioned here because
people often reach for `opt-level` when they mean `debug`.
