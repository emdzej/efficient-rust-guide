---
name: efficient-rust-builds
description: Shrink Rust build artifacts and tune Cargo profiles. Use when a Rust project's target/ directory is huge, the disk fills with build output, debug builds or test binaries are very large, the user asks about debug info, incremental compilation, build-dir, sccache or release binary size, or asks to optimise Cargo.toml profiles.
compatibility: Needs cargo (1.100 verified). The helper scripts need bash and standard coreutils; sccache, cargo-sweep and cargo-bloat are optional.
metadata:
  repo: emdzej/efficient-rust-guide
  verified-with: "cargo 1.100.1, Linux x86-64"
---

# Efficient Rust builds

Most of a big `target/` is **debug info** and **duplicate copies** (several profiles, several checkouts). Fix
those two things before anything exotic. Measure before and after; do not guess.

## 1. Measure first

Script paths are relative to this skill's folder.

```bash
scripts/audit.sh ~/Projects          # every cargo target dir, split into debug / release / incremental
cargo tree -d                        # dependencies compiled in two versions
```

State the numbers to the user. If nothing is large, stop: there is nothing to optimise.

## 2. Apply the profile change (largest saving, no downside to build time)

Add to the workspace root `Cargo.toml` (or to `~/.cargo/config.toml` for every project of the user):

```toml
[profile.dev]
debug = "line-tables-only"

[profile.dev.package."*"]
debug = false          # third-party crates: no debug info

[profile.test]
debug = "line-tables-only"
```

Measured on a nine-crate workspace, cold builds: dev build 3504 MB to 1496 MB (-57%), `cargo test --no-run`
4682 MB to 1720 MB (-63%). Dev build time unchanged (about 140-160 s). Backtraces keep file:line.

Trade-off to tell the user: a debugger can no longer show local variables. For one crate you step through:
`[profile.dev.package.<crate>] debug = true`.

Do not change `[profile.release]` to reduce `target/`; it does not (see 5).

## 3. Cheap structural savings

- `cargo check` instead of `cargo build` when only compilation matters (758 MB vs 3504 MB on the same project).
- Build only what is needed: `cargo build -p <crate>`, `cargo test -p <crate> --lib`. Every binary and integration
  test file links its own executable.
- `CARGO_INCREMENTAL=0` for CI and one-shot builds (incremental data is useless there). Keep it on for local
  edit-compile loops.
- `build.build-dir` keeps intermediates out of `target/`:
  `[build] build-dir = "{cargo-cache-home}/build/{workspace-path-hash}"` in `~/.cargo/config.toml`.
  It moves bytes rather than removing them; verify support with a scratch crate first.

## 4. Several checkouts of the same project

Prefer **sccache** (`RUSTC_WRAPPER=sccache`, `SCCACHE_CACHE_SIZE=10G`) over a shared `target-dir`. A shared
target dir serialises builds on a lock and different feature sets keep invalidating each other. sccache does not
cache incremental compiles, so only dependencies are served from it, which is the bulk of the work.

## 5. Release binaries (different goal)

```toml
[profile.release]
lto = "thin"
codegen-units = 1
strip = "symbols"
# panic = "abort"   # only if nothing relies on unwinding
```

Shrinks shipped binaries (measured: 10.9 MB to 1.6 MB, 24.1 MB to 15.8 MB) but not `target/`, and release
builds get about 9% slower. Ask before enabling `panic = "abort"`.

## 6. Verify

Rebuild into a throwaway dir and compare, e.g. `scripts/measure.sh --dir . -- --workspace` (builds nine variants,
needs free disk of about one full build, takes nine clean builds). Report before/after sizes. Do not claim a saving
you did not measure.

## Rules

- Never delete `target/` directories as part of tuning; use the `rust-target-cleanup` skill, which dry-runs first.
- Editing the user's `~/.cargo/config.toml` affects all their projects: prefer the workspace `Cargo.toml` unless asked.
- A profile change forces one full rebuild. Say so.

Full guide with measurements: https://github.com/emdzej/efficient-rust-guide
