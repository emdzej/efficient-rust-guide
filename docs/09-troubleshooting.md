# 09 — Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `target/` is 10 GB+ and you did not do anything unusual | debug info, several profiles, several checkouts | [02](02-debug-info.md), then [05](05-pruning.md) |
| A full rebuild after changing only a profile setting | any change to `debug`, `opt-level` or `lto` changes the compiler flags, so every crate is rebuilt once | expected; it settles |
| A full rebuild after `rustup update` | a new compiler cannot reuse old artifacts | expected; `cargo sweep --installed` then removes the old ones |
| "Blocking waiting for file lock on build directory" | another cargo (often rust-analyzer, or a second terminal) holds the lock; or a shared `target-dir` | wait; or give rust-analyzer its own target dir: set `rust-analyzer.cargo.targetDir` to `true` in the editor |
| Disk fills again soon after cleaning | rust-analyzer builds into `target/` with its own flags, which can keep a second copy and fight with your terminal builds | set `"rust-analyzer.cargo.targetDir": true`: it then uses `target/rust-analyzer`, which is safe to delete |
| Backtraces show only addresses | `strip = "symbols"` or `debug = false` | keep `line-tables-only` in dev; use `strip = "debuginfo"` for release if you want symbol names |
| Debugger shows no local variables | `debug = "line-tables-only"` | override one crate: `[profile.dev.package.<crate>] debug = true` |
| `cargo build --config 'build.build-dir=...'` is rejected | cargo too old for `build.build-dir` | `rustup update` |
| sccache reports 0 hits | `RUSTC_WRAPPER` not exported in the shell cargo runs in; or incremental on for your own crate | `sccache --show-stats` after a build; set `CARGO_INCREMENTAL=0` to test |
| A deleted `target/` and the next build is slow | that is the price | use sccache so most of it is a cache read ([04](04-sharing.md)) |
| `prune.sh` found no target dirs | roots do not contain them, or they use `build.target-dir` elsewhere | `./scripts/prune.sh --root /path/to/projects`; look at `~/.cargo/build` and your configured `target-dir` |
