#!/usr/bin/env bash
# Measure what each setting does to YOUR project: size of target/ and wall time for a clean build.
# Builds into throwaway target dirs, never touches your real target/. Needs free disk of about one full build.
#   scripts/measure.sh [--dir PROJECT] [--keep] [-- extra cargo args, e.g. --workspace]
# Prints a table; every row is a from-scratch build, so it takes (variants x your clean build time).
set -u
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/lib/common.sh"
dir=$PWD; keep=0; extra=()
while [ $# -gt 0 ]; do
  case $1 in --dir) dir=${2:?}; shift;; --keep) keep=1;; --) shift; extra=("$@"); break;; -h|--help) sed -n '2,6p' "$0"; exit 0;; *) die "unknown option $1";; esac; shift
done
cd "$dir" || die "no such dir $dir"; [ -f Cargo.toml ] || die "no Cargo.toml in $dir"
base=$(mktemp -d "${TMPDIR:-/tmp}/rust-measure.XXXXXX")
# Warn if the scratch space is tmpfs/too small.
avail=$(df -Pk "$base" | awk 'NR==2{print $4}'); [ "$avail" -gt 10485760 ] || warn "only $(human "$avail") free in $base; set TMPDIR to a bigger disk"
printf '%-34s %10s %8s\n' VARIANT SIZE SECONDS
run() { # name, then "VAR=val ..." words, then -- cargo args
  local name=$1; shift; local envs=(); while [ "$1" != -- ]; do envs+=("$1"); shift; done; shift
  local slug; slug=$(printf %s "$name" | tr -c "A-Za-z0-9" _); local t="$base/$slug"; local s=$SECONDS
  env CARGO_TARGET_DIR="$t" "${envs[@]}" cargo "$@" "${extra[@]}" >"$base/$slug.log" 2>&1 || { printf '%-34s %10s %8s\n' "$name" FAILED "-"; return; }
  printf '%-34s %10s %8s\n' "$name" "$(human "$(kib_of "$t")")" "$((SECONDS - s))"
  [ $keep -eq 1 ] || rm -rf "$t"
}
run "dev: defaults"                          X=1 -- build
run "dev: debug=line-tables-only"            CARGO_PROFILE_DEV_DEBUG=line-tables-only -- build
run "dev: debug=false"                       CARGO_PROFILE_DEV_DEBUG=false -- build
run "dev: debug=false, no incremental"       CARGO_PROFILE_DEV_DEBUG=false CARGO_INCREMENTAL=0 -- build
run "check"                                  X=1 -- check
run "test --no-run: defaults"                X=1 -- test --no-run
run "test --no-run: debug=false"             CARGO_PROFILE_DEV_DEBUG=false CARGO_PROFILE_TEST_DEBUG=false -- test --no-run
run "release: defaults"                      X=1 -- build --release
run "release: thin LTO, strip, abort"        CARGO_PROFILE_RELEASE_LTO=thin CARGO_PROFILE_RELEASE_CODEGEN_UNITS=1 CARGO_PROFILE_RELEASE_STRIP=symbols CARGO_PROFILE_RELEASE_PANIC=abort -- build --release
[ $keep -eq 1 ] && say "kept in $base" || rm -rf "$base"
