# Trendy Combinations - Trendy.py

This script builds every combination of the unique values in the `Type` and `Stream` columns of `trendyscreen-channels.xlsx` and saves them to a new Excel file.

## How it works

1. Reads `trendyscreen-channels.xlsx` from the current directory with pandas (`openpyxl` engine).
2. Takes the unique, non-empty values of the `Type` column and of the `Stream` column.
3. Builds the cartesian product of the two lists (`itertools.product`).
4. Writes the combinations to `trendy.xlsx` with the columns `Type` and `Stream`.

## Usage

Run from the folder that contains `trendyscreen-channels.xlsx`:

```shell
python3 Trendy.py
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

# Create a DataFrame from the combinations
kombinationer_df = pd.DataFrame(kombinationer, columns=['Type', 'Stream'])

# Save the DataFrame to an Excel file
kombinationer_df.to_excel('trendy.xlsx', index=False)

print("Combinations saved to trendy.xlsx")
```
