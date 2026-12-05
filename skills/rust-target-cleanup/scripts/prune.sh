#!/usr/bin/env bash
# Reclaim space from cargo target directories. DRY RUN unless --execute.
#   scripts/prune.sh [--execute] [--older-than DAYS] [--incremental] [--all-profiles] [--root DIR ...]
#
#   (default)         for target dirs not built in the last 14 days, delete the whole target dir
#   --older-than N    change that threshold (days)
#   --incremental     in EVERY target dir, delete only debug/incremental and release/incremental (cheap, keeps dependencies)
#   --all-profiles    with --older-than: also include target dirs used recently (i.e. every target dir). Use with care.
#
# Only directories that cargo itself created (they carry a cargo CACHEDIR.TAG or .rustc_info.json) are touched.
# Nothing is lost that a rebuild cannot recreate, but a rebuild costs minutes; dry-run first.
set -u
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/lib/common.sh"
exec_=0; days=14; incr=0; all=0; roots=()
while [ $# -gt 0 ]; do
  case $1 in
    --execute) exec_=1;; --older-than) days=${2:?}; shift;; --incremental) incr=1;; --all-profiles) all=1;;
    --root) roots+=("${2:?}"); shift;;
    -h|--help) sed -n '2,12p' "$0"; exit 0;; *) die "unknown option $1";;
  esac; shift
done
[ ${#roots[@]} -eq 0 ] && for r in "$HOME/Projects" "$HOME/src"; do [ -d "$r" ] && roots+=("$r"); done
[ ${#roots[@]} -gt 0 ] || die "no roots found; pass --root DIR"

freed=0
act() { # path
  [ "$(kib_of "$1")" -gt 0 ] || return 0
  local k; k=$(kib_of "$1"); freed=$((freed + k))
  if [ $exec_ -eq 1 ]; then rm -rf -- "$1" && say "removed  $(human "$k")  $1"; else say "would remove  $(human "$k")  $1"; fi
}
newest_mtime_days() { # target dir -> whole days since the newest file; "unknown" if it has no files
  local t; t=$(newest_epoch "$1")
  [ -n "$t" ] || { echo unknown; return; }
  awk -v t="$t" -v n="$(date +%s)" 'BEGIN{printf "%d", (n-t)/86400}'
}
while read -r t; do
  [ -n "$t" ] || continue
  if [ $incr -eq 1 ]; then
    for i in "$t"/*/incremental; do [ -d "$i" ] && act "$i"; done
    continue
  fi
  age=$(newest_mtime_days "$t")
  if [ "$age" = unknown ]; then say "keep     age unknown  $t"
  elif [ "$age" -ge "$days" ] || [ $all -eq 1 ]; then act "$t"; else say "keep     ${age}d old  $t"; fi
done < <(find_targets "${roots[@]}" | sort -u)
say
[ $exec_ -eq 1 ] && say "freed about $(human "$freed")" || say "dry run: $(human "$freed") would be freed. Re-run with --execute."
