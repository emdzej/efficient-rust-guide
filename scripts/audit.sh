#!/usr/bin/env bash
# Read-only. Shows every cargo target directory under the given roots (default: ~/Projects, ~/src, cwd),
# how big it is, how much of that is debug info-heavy `debug/`, `release/`, `incremental/`, and when it was last used.
#   scripts/audit.sh [ROOT...]
set -u
HERE=$(cd "$(dirname "$0")" && pwd); . "$HERE/lib/common.sh"
roots=("$@"); [ ${#roots[@]} -eq 0 ] && for r in "$HOME/Projects" "$HOME/src" "$PWD"; do [ -d "$r" ] && roots+=("$r"); done
say "${B}cargo target directories${R}"
printf '%8s  %8s  %8s  %8s  %s\n' TOTAL debug release incr "PATH (last build)"
total=0
while read -r t; do
  [ -n "$t" ] || continue
  k=$(kib_of "$t"); total=$((total + k))
  last=$(find "$t" -maxdepth 2 -type f -printf '%TY-%Tm-%Td\n' 2>/dev/null | sort | tail -1)
  printf '%s\t%8s  %8s  %8s  %8s  %s (%s)\n' "$k" "$(human "$k")" "$(human "$(kib_of "$t/debug")")" "$(human "$(kib_of "$t/release")")" \
    "$(human "$(kib_of "$t/debug/incremental")")" "${t%/target}" "${last:-?}"
done < <(find_targets "${roots[@]}" | sort -u) | LC_ALL=C sort -rn | cut -f2-
say
say "registry and git caches (shared by every project):"
for d in "$HOME/.cargo/registry" "$HOME/.cargo/git" "$HOME/.cargo/build" "$HOME/.cache/sccache"; do [ -d "$d" ] && printf '%8s  %s\n' "$(human "$(kib_of "$d")")" "$d"; done
exit 0
