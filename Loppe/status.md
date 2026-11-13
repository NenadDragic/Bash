# Børneloppen Stand Status - status.py

This script reads every CSV file produced by [`main.py`](main.md) / [`Loppe.sh`](Loppe.md) and prints, per file, how many products belong to one stand and what their prices add up to.

## How it works

1. Lists all `.csv` files in `/home/admina/Loppe` and sorts them by modification time, newest first.
2. For each file, reads it with `csv.reader` and looks at column 3 (stand) and column 4 (price) of every row with at least four fields.
3. Cleans the price text: removes ` kr.`, then all `,` and `.` characters, converts the rest to a number, and at the end divides the file's sum by 100 (so `1.234,50 kr.` counts as 1234.50).
4. Counts the row and adds its price if the stand number equals `target_stand`.
5. Prints one line per file: `Status for <file>: Antal fundet: <count> | Total beløb: <sum> kr.`

## Usage

```shell
python3 ~/Loppe/status.py
```

### Configuration (bottom of the script)

| Variable | Value | Meaning |
| --- | --- | --- |
| `folder_path` | `/home/admina/Loppe` | Folder with the CSV files |
| `target_stand` | `54` | Stand number to sum up |

## Notes

- The price handling assumes every price has two decimals (`25,00 kr.`). A price written without decimals (`25 kr.`) would be counted as 0.25.
- The header row of each file (and any row whose stand is not a number) produces a harmless "Fejl: Stand er ikke et tal" line.
- Read-only: the script changes no files.
- Messages are in Danish.
