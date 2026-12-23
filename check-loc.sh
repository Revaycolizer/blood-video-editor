#!/bin/sh
# Fails (exit 1) when any git-tracked or untracked-not-ignored text file exceeds 100 lines.
# Lock files (*.lock, package-lock.json) are excepted. Prints each count and the summary.
LIMIT=100
cd "$(dirname "$0")" || exit 2
over=0
total=0
for f in $(git ls-files --cached --others --exclude-standard | sort -u); do
  [ -f "$f" ] || continue
  case "$f" in *.lock|*package-lock.json) continue ;; esac
  grep -Iq . "$f" 2>/dev/null || continue
  n=$(wc -l < "$f")
  total=$((total + 1))
  printf '%5d %s\n' "$n" "$f"
  if [ "$n" -gt "$LIMIT" ]; then
    echo "  ^ OVER $LIMIT: $f ($n lines)"
    over=$((over + 1))
  fi
done
echo "checked $total files"
echo "$over files over $LIMIT"
[ "$over" -eq 0 ]
