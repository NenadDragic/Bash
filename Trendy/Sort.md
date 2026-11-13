# Trendy Keep List - Sort.py

This script works like [`Trendy.py`](Trendy.md), but first keeps only the rows whose `Type` is `Live Streams` or `Movies`, and saves the resulting combinations as a "keep" list.

## How it works

1. Reads `trendyscreen-channels.xlsx` from the current directory with pandas (`openpyxl` engine).
2. Filters the rows to those where `Type` is `Live Streams` or `Movies`.
3. Takes the unique, non-empty `Type` and `Stream` values of the filtered rows and builds their cartesian product.
4. Writes the combinations to `Trendy_Keep.xlsx` with the columns `Type` and `Stream`.

## Usage

Run from the folder that contains `trendyscreen-channels.xlsx`:

```shell
python3 Sort.py
```

Requires `pandas` and `openpyxl`.

```python
import pandas as pd
from itertools import product

# Load the Excel file
df = pd.read_excel('trendyscreen-channels.xlsx', engine='openpyxl')

# Filter the DataFrame based on the 'Type' column
df_filtered = df[df['Type'].isin(["Live Streams", "Movies"])]
    
# Find unique values in the specified columns from the filtered DataFrame
unikke_A = df_filtered['Type'].dropna().unique()
unikke_B = df_filtered['Stream'].dropna().unique()

# Generate all combinations
kombinationer = list(product(unikke_A, unikke_B))

# Create a DataFrame from the combinations
kombinationer_df = pd.DataFrame(kombinationer, columns=['Type', 'Stream'])

# Save the DataFrame to an Excel file
kombinationer_df.to_excel('Trendy_Keep.xlsx', index=False)

print("Combinations saved to Trendy_Keep.xlsx")
```
