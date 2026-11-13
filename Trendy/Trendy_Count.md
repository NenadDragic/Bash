# Trendy Combination Count - Trendy_Count.py

This script prints a numbered list of every combination of the unique `Type` and `Stream` values in `trendyscreen-channels.xlsx`. It is the print-only variant of [`Trendy.py`](Trendy.md).

## How it works

1. Reads `trendyscreen-channels.xlsx` from the current directory with pandas (`openpyxl` engine).
2. Takes the unique, non-empty values of the `Type` and `Stream` columns and builds their cartesian product.
3. Prints each combination with a running number (`1: ('Live Streams', '...')`); the last number is the total count. No file is written.

## Usage

Run from the folder that contains `trendyscreen-channels.xlsx`:

```shell
python3 Trendy_Count.py
```

Requires `pandas` and `openpyxl`.

```python
import pandas as pd
from itertools import product

# Load the Excel file
df = pd.read_excel('trendyscreen-channels.xlsx', engine='openpyxl')

# Find unique values in the specified columns
unikke_A = df['Type'].dropna().unique()
unikke_B = df['Stream'].dropna().unique()

# Generate all combinations
kombinationer = list(product(unikke_A, unikke_B))

# Print the combinations with line count
for index, kombi in enumerate(kombinationer, start=1):
    print(f"{index}: {kombi}")
```
