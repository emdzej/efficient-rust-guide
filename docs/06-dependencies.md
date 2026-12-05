# 06 — Dependencies and features

Compile time and disk use both scale with how many crates you build. Pruning the graph helps every profile,
every checkout and every CI run at once.

## Read the graph

```bash
cargo tree -d                        # crates compiled in more than one version
cargo tree -e features -i tokio      # why is this crate, with these features, in the build?
cargo tree --workspace --depth 1     # direct dependencies per workspace member
```

`cargo tree -d` is the first one to run: each duplicate is compiled and stored twice. Fix by aligning
version requirements across your own crates (use `[workspace.dependencies]`), then `cargo update -p <crate>`.
Duplicates caused by a third-party crate are usually not yours to fix.

## Switch off default features you do not use

```toml
[dependencies]
reqwest = { version = "0.12", default-features = false, features = ["rustls-tls", "json"] }
tokio   = { version = "1", features = ["rt-multi-thread", "net", "macros"] }   # not "full"
```

`features = ["full"]` is the most common avoidable cost: it compiles every module of the crate. List what you use.

In a workspace, set the feature list once under `[workspace.dependencies]` and have members inherit it
(`tokio.workspace = true`), so feature unification does not quietly turn things back on.

## Find what is unused

```bash
cargo +nightly udeps --workspace     # dependencies declared but never used   (cargo install cargo-udeps)
cargo machete                        # faster, heuristic, stable toolchain     (cargo install cargo-machete)
```

`cargo machete` can false-positive on crates used only via macros; check before deleting.

## Build scripts and proc macros

They compile for the **host**, with `[profile.<name>.build-override]` settings, and they run before everything
that depends on them, so one heavy `build.rs` serialises your build. Recent cargo compiles build scripts with
no debug info and `opt-level = 0` by default. Heavy ones (a C library built from source, bindgen) are worth
pointing at a system library instead where the crate offers a feature for it.

## Dev-only code stays out of normal builds

Put test helpers, fixtures and heavy dev tools behind `[dev-dependencies]`: they build for `cargo test` only,
not for `cargo build`. Check a crate does not list its test framework under `[dependencies]`.
