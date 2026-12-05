# 04 — One copy instead of many

If you have several checkouts of a project (clones, `git worktree`s, a release branch next to `main`), each
compiles and stores the same dependencies. There are three ways to stop paying for that, with different trade-offs.

| Approach | Shares | Disk | Catch |
|---|---|---|---|
| **sccache** | compiled crates, across projects and checkouts | one capped cache | does not cache incremental or some crate types; first build still fills each `target/` |
| **Shared `target-dir`** | the whole target dir | smallest | cargo locks it; different features or flags keep invalidating each other |
| **Fewer checkouts** | n/a | n/a | `git worktree` shares git, not `target/` |

## sccache (recommended)

A compiler wrapper that stores compiled crates by content and serves them back for any project that needs the
same crate with the same flags.

```bash
cargo install sccache                       # or: brew install sccache / your package manager
export RUSTC_WRAPPER=sccache                # or in ~/.cargo/config.toml: [build] rustc-wrapper = "sccache"
export SCCACHE_CACHE_SIZE=10G               # default is 10 GiB
sccache --show-stats
```

Verified on a toy project with two dependencies, built twice into two different empty target directories:

```
first build   15 compile requests   0 cache hits   6 cache misses   9 non-cacheable calls
second build  30 compile requests   4 cache hits   8 cache misses  (cumulative)
```

The second checkout got **4 of its 6 cacheable compiles from the cache**. The "non-cacheable" calls are cargo's
probing calls (`rustc -vV`, crate-type queries) and build scripts; they are expected, not a problem.

Things to know:

- **Incremental compilation and sccache do not mix.** sccache does not cache incremental compiles. Your own
  workspace crates then compile normally in dev, and only dependencies come out of the cache, which is what you
  want, because dependencies are the bulk. In CI set `CARGO_INCREMENTAL=0` so everything is cacheable.
- **The cache is capped.** Old entries are evicted automatically, so it cannot grow without bound the way
  per-project `target/` dirs do.
- **It does not shrink `target/`.** Each `target/` still holds the artifacts it was given; sccache removes the
  *compile time*, which lets you delete `target/` directories freely ([05](05-pruning.md)) and get them back cheaply.
- Stop the background server with `sccache --stop-server` if you need to free its memory.

## Shared `target-dir`

```toml
# ~/.cargo/config.toml
[build]
target-dir = "~/.cache/cargo-target"
```

or per project: `CARGO_TARGET_DIR=~/.cache/cargo-target cargo build`.

All projects then use one tree, so dependencies compile once. The costs are real:

- **One build at a time.** Cargo holds a lock on the target dir, so a second `cargo` command waits
  ("Blocking waiting for file lock on build directory").
- **Different feature sets, toolchains or profile settings overwrite each other's fingerprints**, so two
  projects that unify `tokio` differently rebuild it back and forth.
- **Binaries from different projects share `target/debug/`**, so same-named bins collide.

Use it for a single project across several worktrees that always build the same way. For unrelated projects use
sccache instead.

## `build-dir` per path

[`build.build-dir`](03-incremental-and-build-dir.md) with `{workspace-path-hash}` gives each checkout its own
intermediate directory. It does not share, but it puts every checkout's heavy data in one place you can see and prune.

## Worktrees

`git worktree add ../proj-feature feature` shares the git objects, not the build. A worktree you keep for a
week costs a full `target/`. Prune idle ones ([05](05-pruning.md)) or build in a shared target dir **only if**
the worktrees build the same way.
