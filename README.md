# Efficient Rust builds

A guide to making Rust's `target/` directory, and the builds that fill it, much smaller. It covers where the
space goes, the profile settings that remove most of it, how to share work between checkouts, how to prune safely,
and what to do in CI. It comes with scripts, config you can paste, and **skills for AI coding agents** in the
[Agent Skills](https://agentskills.io) format.

Everything measured here was run on **cargo/rustc 1.100.1**, Linux x86-64, 8 cores, on one real project: a
nine-crate workspace (async networking, SQLCipher, UniFFI bindings) plus a GTK app. Numbers are from that project,
not a benchmark suite. Where a tool was installed and tried, the guide says what was observed; where it only
repeats the tool's documentation, it says that too.

## The 60-second version

```bash
./scripts/audit.sh ~/Projects          # how big is it, and where
```

Put this in the workspace `Cargo.toml` (or `~/.cargo/config.toml`, see [`examples/`](examples)):

```toml
[profile.dev]
debug = "line-tables-only"
[profile.dev.package."*"]
debug = false
[profile.test]
debug = "line-tables-only"
```

```bash
./scripts/prune.sh                     # dry run: whole target dirs nobody has built in 14 days
```

## What it buys

Cold builds of the same workspace, whole `target/` size:

| Build | Default | With the settings above | Change |
|---|---|---|---|
| `cargo build --workspace` | 3504 MB | 1496 MB | **−57%** |
| `cargo test --no-run` | 4682 MB | 1720 MB (`debug = false`) | **−63%** |
| `cargo check --workspace` | | 758 MB | −78% vs default build |
| `--release`, stripped, thin LTO | 10.9 MB / 24.1 MB binaries | 1.6 MB / 15.8 MB | −85% / −35% (binaries; `target/` unchanged) |

Build **time** did not move for dev builds (140-160 s either way). The saving is disk, link size and cache size.

## Contents

| | |
|---|---|
| [01 Where the space goes](docs/01-where-the-space-goes.md) | anatomy of `target/`, what is safe to delete, how to measure |
| [02 Debug info and profiles](docs/02-debug-info.md) | the biggest saving, with measurements and the debugger trade-off |
| [03 Incremental data and `build-dir`](docs/03-incremental-and-build-dir.md) | when incremental pays, and moving intermediates out of `target/` |
| [04 One copy instead of many](docs/04-sharing.md) | sccache, shared `target-dir`, worktrees |
| [05 Pruning](docs/05-pruning.md) | `prune.sh`, `cargo clean`, cargo-sweep, cargo-cache |
| [06 Dependencies and features](docs/06-dependencies.md) | `cargo tree -d`, default features, unused crates |
| [07 Release builds and binary size](docs/07-release-binaries.md) | LTO, strip, panic=abort, measured |
| [08 CI](docs/08-ci.md) | what to cache and what to switch off |
| [09 Troubleshooting](docs/09-troubleshooting.md) | symptoms and fixes |

**Scripts** (safe to re-run; the destructive one is dry-run by default)

| | |
|---|---|
| [`audit.sh`](scripts/audit.sh) | read-only: every cargo target dir under your project roots, split into debug / release / incremental |
| [`prune.sh`](scripts/prune.sh) | reclaim space; dry-run unless `--execute`; only touches directories cargo created |
| [`measure.sh`](scripts/measure.sh) | build your project into throwaway dirs under nine setting combinations and print size and time |

**Examples** — [`cargo-config.toml`](examples/cargo-config.toml), [`Cargo-profiles.toml`](examples/Cargo-profiles.toml),
[`github-actions.yml`](examples/github-actions.yml).

**[`AGENTS.md`](AGENTS.md)** — operating rules for AI coding agents working on Rust projects: measure first,
never delete without a dry run, what to put in profiles.

**[`skills/`](skills)** — Agent Skills (see below).

## Agent skills

Three skills in the open [Agent Skills](https://agentskills.io/specification) format, usable by Claude Code and
any other client that supports it:

| Skill | Use it when |
|---|---|
| [`efficient-rust-builds`](skills/efficient-rust-builds/SKILL.md) | a Rust project's `target/` is huge, builds are slow to link, or someone asks to tune Cargo profiles |
| [`rust-target-cleanup`](skills/rust-target-cleanup/SKILL.md) | disk is full of build artifacts and you need to reclaim it safely |
| [`rust-ci-caching`](skills/rust-ci-caching/SKILL.md) | setting up or fixing build caching for Rust in CI |

Install (copies the folders into the skills directory; re-run to update):

```bash
./scripts/install-skills.sh                 # to ~/.claude/skills (Claude Code)
./scripts/install-skills.sh --agents        # also to ~/.agents/skills
./scripts/install-skills.sh --dir DIR       # anywhere else, e.g. a project's .claude/skills
./scripts/install-skills.sh --check         # validate only
```

## Sources

- The Cargo Book: [profiles](https://doc.rust-lang.org/cargo/reference/profiles.html), [config](https://doc.rust-lang.org/cargo/reference/config.html)
- [sccache](https://github.com/mozilla/sccache), [cargo-sweep](https://github.com/holmgr/cargo-sweep), [cargo-cache](https://github.com/matthiaskrgr/cargo-cache), [cargo-bloat](https://github.com/RazrFalcon/cargo-bloat)
- [Agent Skills specification](https://agentskills.io/specification)
