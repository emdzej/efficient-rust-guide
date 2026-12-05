# 03 — Incremental data and `build-dir`

## Incremental compilation

Dev builds keep per-crate incremental state so an edit recompiles a fraction of the crate. It is stored in
`target/debug/incremental/` and applies to **your workspace crates only**, never to registry dependencies.

Measured on the same workspace: turning it off saved about **140 MB of a 1.4 GB build (10%)**, and a long-lived
checkout grows it far more, because it accumulates as you work
(`hush`: 1.0 GB of incremental data after a few days of work).

| Situation | Setting |
|---|---|
| Edit-and-rebuild on your own machine | leave it **on** (the default). It is what makes the second build fast |
| CI, or any fresh checkout that builds once | `CARGO_INCREMENTAL=0`. Nothing reuses it, and it only makes the cache bigger |
| Disk is tight and you rebuild rarely | `incremental = false` under `[profile.dev]` |
| Reclaim space without a full rebuild | `./scripts/prune.sh --incremental` deletes only the incremental dirs |

Release builds are non-incremental by default.

## `build.build-dir`: separate intermediate artifacts from outputs

Cargo can put **intermediate** files (compiled dependencies, build script output, incremental state) in a
different place from the **final** artifacts (your binaries, libraries and `cargo doc` output). It is a config
setting, not a flag:

```toml
# ~/.cargo/config.toml   (or a project's .cargo/config.toml)
[build]
build-dir = "{cargo-cache-home}/build/{workspace-path-hash}"
```

Verified on cargo 1.100: with that setting, `target/` contains only the final binaries and a `CACHEDIR.TAG`,
and the compiled dependency graph lives under `~/.cargo/build/<hash>/`. Two template variables are supported
and useful:

| Variable | Expands to |
|---|---|
| `{cargo-cache-home}` | `~/.cargo` (or `$CARGO_HOME`) |
| `{workspace-path-hash}` | a hash of the workspace's path, so each checkout gets its own directory |

Why this is worth doing:

- **`target/` becomes small** and safe to keep, copy, or hand to a packaging step.
- **All intermediate data lives in one tree**, so one command sees it and one command prunes it
  (`scripts/audit.sh` knows about `~/.cargo/build`; `du -sh ~/.cargo/build/*` shows each workspace).
- **Backup tools, IDE indexers and `rsync` exclusions** only need to ignore one directory.
- **Deleting the build cache does not delete the artifact you just produced.**

What it does not do: it does not share anything between checkouts (the hash is per path on purpose) and it does
not make the total smaller. It moves the bytes to where you can manage them. For sharing, see [04](04-sharing.md).

Check that your cargo supports it: `cargo build --config 'build.build-dir="/tmp/probe"'` in a scratch crate
should create `/tmp/probe/`. If cargo rejects the key, update the toolchain (`rustup update`).

## `cargo check` instead of `cargo build`

`cargo check` produces metadata only (no object code, no linking). Measured on the workspace above: **758 MB
against 3504 MB for a default debug build** and noticeably quicker to repeat. If a task only needs "does this
compile", use it. It cannot run tests or produce binaries, and it still builds proc macros and build scripts
natively.

## Build only what you need

```bash
cargo build -p my-cli                  # one crate and its dependencies, not the whole workspace
cargo test -p my-core --lib            # skip integration test binaries you are not touching
```

Every extra binary and integration-test file links its own executable. In a workspace with a heavy crate
(here, one that produces a C-ABI shared library, a static library and a bindings generator) building it
only when you work on it is the cheapest saving there is.
