# shellcheck shell=bash
# Shared helpers. Source, don't execute.
set -u
if [ -t 1 ]; then B=$'\033[1m'; R=$'\033[0m'; Y=$'\033[33m'; else B=; R=; Y=; fi
say()  { printf '%s\n' "$*"; }
warn() { printf '%swarning:%s %s\n' "$Y" "$R" "$*" >&2; }
die()  { printf 'error: %s\n' "$*" >&2; exit 1; }

# kib_of DIR -> size in KiB (0 if missing)
kib_of() { [ -e "$1" ] && du -sk "$1" 2>/dev/null | cut -f1 || echo 0; }

# human KIB -> "1.2G"
human() {
  awk -v k="$1" 'BEGIN{ s="K M G T"; split(s,u," "); i=1; v=k; while (v>=1024 && i<4) { v/=1024; i++ } printf (i==1?"%d%s":"%.1f%s"), v, u[i] }'
}

# find_targets ROOT... -> every cargo target directory under the roots (has CACHEDIR.TAG from cargo, or .rustc_info.json)
find_targets() {
  find "$@" -maxdepth 6 -type d -name target -prune 2>/dev/null | while read -r d; do
    if [ -f "$d/.rustc_info.json" ] || grep -qs 'cargo' "$d/CACHEDIR.TAG" 2>/dev/null; then printf '%s\n' "$d"; fi
  done
}

# Portable (GNU and BSD/macOS) modification times.
# newest_epoch DIR -> newest file mtime (epoch seconds) within 2 levels; empty if there are no files.
if stat -c %Y / >/dev/null 2>&1; then
  newest_epoch() { find "$1" -maxdepth 2 -type f -exec stat -c %Y {} + 2>/dev/null | sort -n | tail -1; }
else
  newest_epoch() { find "$1" -maxdepth 2 -type f -exec stat -f %m {} + 2>/dev/null | sort -n | tail -1; }
fi
# day_of EPOCH -> YYYY-MM-DD
day_of() { date -d "@$1" +%Y-%m-%d 2>/dev/null || date -r "$1" +%Y-%m-%d 2>/dev/null || echo "?"; }
