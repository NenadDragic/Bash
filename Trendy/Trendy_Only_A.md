# Trendy Unique Types - Trendy_Only_A.py

This script extracts the unique values of the `Type` column (column A) of `trendyscreen-channels.xlsx` and saves them to a new Excel file.

## How it works

1. Reads `trendyscreen-channels.xlsx` from the current directory with pandas (`openpyxl` engine).
2. Takes the unique, non-empty values of the `Type` column.
3. Writes them to `trendy_column_A.xlsx` in a single column named `Type`.

## Usage

Run from the folder that contains `trendyscreen-channels.xlsx`:

```shell
python3 Trendy_Only_A.py
```

Requires `pandas` and `openpyxl`.

```python
import pandas as pd

# Load the Excel file
df = pd.read_excel('trendyscreen-channels.xlsx', engine='openpyxl')

# Find unique values in column 'A' (Type)
unikke_A = df['Type'].dropna().unique()

# Create a DataFrame from the unique values of column 'A'
unikke_A_df = pd.DataFrame(unikke_A, columns=['Type'])

# Save the DataFrame to an Excel file
unikke_A_df.to_excel('trendy_column_A.xlsx', index=False)

print("Unique values from column 'A' (Type) saved to trendy_column_A.xlsx")
```
