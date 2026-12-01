#!/bin/bash

# Move all root CSVs to date folders, keeping the oldest per date in root
shopt -s nullglob
declare -A seen=()
for csv in ./[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]_*.csv; do
  date="${csv:2:10}"
  [[ -n "${seen[$date]:-}" ]] && continue
  seen[$date]=1
  files=(./"${date}"_*.csv)   # globs are already sorted
  # Keep the first (oldest) in root, move the rest
  for f in "${files[@]:1}"; do
    mkdir -p "./$date"
    mv -n "$f" "./$date/"
    [[ -e "$f" ]] && echo "Skipped: '$f' (already exists in ./$date/)" >&2
  done
done
