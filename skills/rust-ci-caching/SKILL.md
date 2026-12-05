---
name: rust-ci-caching
description: Set up or fix build caching and settings for Rust in CI (GitHub Actions and similar). Use when a Rust CI job is slow, its cache is huge or never hits, runners run out of disk, or someone asks how to cache cargo or sccache in CI.
compatibility: Any CI that supports environment variables and a directory cache. Examples are for GitHub Actions.
metadata:
  repo: emdzej/efficient-rust-guide
  verified-with: "cargo 1.100.1; CI snippets not run in this repository's own CI"
---

# Rust CI caching

A runner starts empty, builds once, and is discarded. Cache **dependencies**, not your own crates, and switch off
what only helps a developer's edit loop.

## Environment for every job

```yaml
env:
  CARGO_INCREMENTAL: "0"                       # incremental data is large and never reused on a fresh runner
  CARGO_PROFILE_DEV_DEBUG: line-tables-only    # smaller artifacts to cache and link; backtraces keep file:line
  CARGO_PROFILE_TEST_DEBUG: line-tables-only
  CARGO_TERM_COLOR: always
```

Environment variables override `[profile.*]` in Cargo.toml, so this needs no change to the project.
Use `--locked` on build and test so a stale `Cargo.lock` fails the job.

## The cache

```yaml
- uses: dtolnay/rust-toolchain@stable
- uses: Swatinem/rust-cache@v2
```

`Swatinem/rust-cache` keys on `Cargo.lock` and the toolchain and drops workspace-crate output and incremental data
before saving. Pin the action to a version or commit the user's policy accepts, and tell the user it is a
third-party action.

Hand-rolled alternative: cache `~/.cargo/registry` and `target/`, key on `hashFiles('**/Cargo.lock')` plus the
`rustc -V` output, and before saving run `rm -rf target/debug/incremental`.

## Rules of thumb

- One build per profile per job: do not run `cargo build`, then `cargo test`, then `cargo build --release` on the
  same dependencies without a reason.
- Run `cargo check --workspace --locked` before the expensive jobs so type errors fail fast.
- A matrix gets one cache key per leg, or legs overwrite each other.
- If runners still run out of disk, check cache size first, then `cargo test --no-run` binaries (each integration
  test file is its own executable carrying debug info).
- sccache is an alternative for self-hosted runners with persistent disk; with it keep `CARGO_INCREMENTAL=0`.

Do not claim the job got faster until a cache-hit run has been compared with a cold one.

Full guide: https://github.com/emdzej/efficient-rust-guide
