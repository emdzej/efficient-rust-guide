---
name: rust-target-cleanup
description: Safely reclaim disk space from Rust/Cargo build output. Use when the disk is full or the user asks to clean, prune or delete target/ directories, remove old build artifacts, free space from cargo, clean up old toolchains, git worktrees or cargo caches.
compatibility: bash and coreutils. cargo-sweep and cargo-cache are optional extras.
metadata:
  repo: emdzej/efficient-rust-guide
  verified-with: "cargo 1.100.1, cargo-cache 0.8.3"
---

# Rust target cleanup

Deleting build output is reversible only by rebuilding, which can take many minutes. It is also destructive
enough that **the user decides what goes**. Always: audit, dry-run, show, ask, then execute.

## Procedure

Script paths are relative to this skill's folder.

1. **Audit** (read-only). Show the user the table.
   ```bash
   scripts/audit.sh ~/Projects          # or the roots the user names
   ```
2. **Dry-run** the candidate action and show its output verbatim. `prune.sh` does nothing without `--execute`:
   ```bash
   scripts/prune.sh                     # whole target dirs not built in 14 days
   scripts/prune.sh --older-than 30     # a stricter threshold
   scripts/prune.sh --incremental       # only incremental/ in every target dir (keeps dependencies)
   ```
3. **Ask** which entries to remove. Treat any `target/` that was built today as in use. A directory belonging to a
   worktree, branch or project the user is working on is theirs to decide about, not yours.
4. **Execute** only what was approved: re-run with `--execute`, or for a single directory `cargo clean` inside
   that project. Report the space freed.

## Choosing the action

| Situation | Action |
|---|---|
| Disk full, want the cheapest win with no rebuild cost for dependencies | `prune.sh --incremental` |
| Old projects and dead worktrees | `prune.sh --older-than N` |
| One project, keep it warm but shed old artifacts | `cargo sweep --dry-run --time 14 .`, then without `--dry-run` |
| After `rustup update` / uninstalling toolchains | `cargo sweep --recursive --installed <root>` (dry-run first) |
| Done with release builds in one project | `cargo clean --release` |
| Registry sources bloat (`~/.cargo`) | `cargo cache` to see, `cargo cache --autoclean` to drop extracted sources (they re-extract) |

`cargo-sweep` and `cargo-cache` are separate installs (`cargo install cargo-sweep cargo-cache`). Do not install
tools without telling the user.

## Never

- Never `rm -rf` a path you derived from a variable without printing it first. `prune.sh` only removes
  directories that carry a cargo `CACHEDIR.TAG` or `.rustc_info.json`.
- Never run with `--execute` on the first invocation.
- Never touch `~/.cargo/bin`, `~/.cargo/config.toml` or `~/.rustup` as part of "cleaning target dirs".
- Do not claim space was freed that you did not measure; compare `audit.sh` output before and after.

If the user wants to stop it happening again, use the `efficient-rust-builds` skill (smaller builds) rather than a
cron job that deletes things.

Full guide: https://github.com/emdzej/efficient-rust-guide
