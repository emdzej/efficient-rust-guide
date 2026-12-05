# 05 — Pruning what you are not using

Cargo's automatic cleanup covers the downloaded crate registry; it does **not** clean `target/`. Old toolchains,
dead branches and abandoned worktrees keep their directories until you remove them.

## The simple, always-safe moves

```bash
./scripts/audit.sh ~/Projects                  # what is there
./scripts/prune.sh                             # DRY RUN: whole target dirs not built in 14 days
./scripts/prune.sh --older-than 30 --execute
./scripts/prune.sh --incremental --execute     # only incremental/ in every target dir
```

`prune.sh` is dry-run unless you pass `--execute`, only touches directories cargo itself created, and says what
it would remove and how much. Example run on the machine this was written on, with `--older-than 1` (the dry run
touches nothing):

```
would remove  3.4G  ~/Projects/hush/apps/linux/target
keep     0d old  ~/Projects/hush-linux-ui/apps/linux/target
keep     0d old  ~/Projects/hush-main/apps/linux/target
keep     0d old  ~/Projects/hush-main/target
would remove  10.3G  ~/Projects/hush/target
would remove  297.0M  ~/Projects/navx-maps/target
```

Deleting a `target/` costs rebuild time and nothing else. With sccache ([04](04-sharing.md)) that cost drops
to the part sccache could not cache.

## Targeted cleaning with cargo

```bash
cargo clean                         # this project's target/
cargo clean -p my-crate             # only my-crate's artifacts
cargo clean --release               # only release/
cargo clean --profile dev
```

`cargo clean --release` is the right tool when you built a release once and are done with it.

## cargo-sweep: by age, by toolchain, by size

```bash
cargo install cargo-sweep
cargo sweep --dry-run --time 14 .             # stuff not used in 14 days, in this project
cargo sweep --recursive --installed ~/Projects  # drop artifacts of toolchains you have uninstalled
cargo sweep --maxsize 5GB                     # shrink this target dir to 5 GB, oldest first
cargo sweep --stamp  &&  ...build...  && cargo sweep --file     # drop everything the last session did not use
```

It works **inside** a `target/`, removing individual stale artifacts and keeping the live ones, which is better
than deleting the whole directory when you want the next build to stay warm. `--installed` matters after
`rustup update`: every old compiler version leaves a full copy of the dependency tree behind. Always use
`--dry-run` first. (Verified here: the dry-run flow and the option list. The deletion paths are as documented by
the tool, not exercised.)

## The registry and git caches

```bash
cargo install cargo-cache
cargo cache                 # sizes of registry, sources, git checkouts
cargo cache --autoclean     # drop extracted sources and git checkouts; they re-extract from the archives
```

On the test machine: 837 MB total, 630 MB of it extracted crate sources that `--autoclean` removes at no real cost.

## Make it a habit

A weekly check is enough. For example a user systemd timer or a cron entry running
`./scripts/prune.sh --older-than 30 --execute` over your project directory. Keep the dry-run output in the log
for a while before trusting it unattended.
