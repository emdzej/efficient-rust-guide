# AGENTS.md

Operating rules for AI coding agents working on Rust projects, to keep build output small and to avoid doing
damage while cleaning it. Copy into a project root or merge into an existing `AGENTS.md` / `CLAUDE.md`. The same
material is packaged as installable skills in [`skills/`](skills). Human-facing detail is in [`docs/`](docs).

## 1. Measure before changing anything

```bash
scripts/audit.sh <project roots>     # sizes of every cargo target dir: debug / release / incremental
cargo tree -d                        # duplicate dependency versions
```

Report numbers. Do not "optimise" a `target/` that is small.

## 2. The settings that matter, in order of payoff

1. `[profile.dev] debug = "line-tables-only"`, `[profile.dev.package."*"] debug = false`,
   `[profile.test] debug = "line-tables-only"`. Measured: -57% dev build, -63% test build, build time unchanged.
2. `cargo check` or `cargo build -p <crate>` instead of building the whole workspace when that is enough.
3. `CARGO_INCREMENTAL=0` in CI and one-shot builds only.
4. sccache (`RUSTC_WRAPPER=sccache`) for several checkouts. Prefer it to a shared `target-dir`.
5. `[profile.release] strip = "symbols"` (and optionally `lto = "thin"`, `codegen-units = 1`) to shrink shipped
   binaries. It does not shrink `target/`.

A profile change forces one full rebuild; say so. Tell the user the debugger trade-off of `line-tables-only`.

## 3. Deleting build output

- Always audit, then dry-run (`scripts/prune.sh` is dry-run by default), then show the output, then ask.
- Treat anything built today, or belonging to a worktree or branch the user is on, as in use.
- Prefer `prune.sh --incremental` or `cargo sweep --dry-run` first: they keep dependencies.
- Never `rm -rf` a path assembled from a variable without printing it. Never delete `~/.cargo/bin`, `~/.rustup`
  or config files as part of a cleanup.
- Do not report space as freed until you measured it again.

## 4. Do not

- Add `panic = "abort"` without asking: it changes behaviour (`catch_unwind`, panic tests).
- Edit `~/.cargo/config.toml` when a workspace `Cargo.toml` change will do; the former affects every project.
- Install cargo plugins (sccache, cargo-sweep, cargo-cache, cargo-bloat) without saying so.
- Set a shared `target-dir` for projects with different feature sets: they invalidate each other and builds serialise on a lock.

## Quick reference

```bash
cargo clean -p <crate> | --release        # targeted clean
cargo sweep --dry-run --time 14 .         # stale artifacts in this project
cargo sweep --recursive --installed ~/Projects   # artifacts of uninstalled toolchains
cargo cache --autoclean                   # extracted registry sources
cargo bloat --release --crates            # which crates dominate a binary
cargo tree -e features -i <crate>         # why is this crate and feature in the build
```
