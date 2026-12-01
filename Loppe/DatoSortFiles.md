# Date Sort Files - DatoSortFiles.sh

This script organizes CSV files in the current directory into date-named subfolders, based on a `YYYY-MM-DD_*.csv` filename pattern, while keeping the oldest file for each date in the root.

## How it works

1. Scans the current directory for files matching `YYYY-MM-DD_*.csv` (digits only in the date) and extracts the unique dates from their filenames.
2. For each date, lists all matching CSV files sorted alphabetically.
3. Keeps the first (oldest) file for that date in the root directory.
4. Creates a subfolder named after the date (if it doesn't already exist) and moves the remaining files for that date into it. A file that already exists in the subfolder is not overwritten: it stays in the root and a `Skipped: ...` message is printed to stderr.

Filenames with spaces are supported. If no files match, the script does nothing.

## Usage

Run this script from the directory containing the dated CSV files.

```shell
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
```
