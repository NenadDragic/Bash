# Børneloppen Scraper - main.py

This script downloads the full product list for one Børneloppen store from the shop's search API and saves it as a CSV file. It is the Python script that [`Loppe.sh`](Loppe.md) runs.

## How it works

1. Checks that the `requests` module can be imported. If not, it looks for `pip`/`pip3` and runs `pip install requests`; if no pip is found it exits with code 1.
2. Calls `https://www.boerneloppen.dk/boerneloppen-theme/searches/search.json` one page at a time, starting at page 1, with a fixed set of query parameters (store ID `12`, sorted by `image` descending, inactive products excluded).
3. For each page, takes the fields `name`, `store`, `stand` and `price` of every item and appends them as rows to `/home/admina/Loppe/output.csv` (UTF-8 with BOM). The header row is written once, before the first page.
4. Stops when a page returns no `data` (or the request fails with a non-200 status) and prints where the file was saved.

## Usage

```shell
python3 ~/Loppe/main.py
```

Normally it is started by `Loppe.sh` (from cron, see `crontab.cfg`), which afterwards renames `output.csv` to a timestamped file.

### Configuration (in the script)

| Variable | Value | Meaning |
| --- | --- | --- |
| `BASE_URL` | `https://www.boerneloppen.dk/boerneloppen-theme/searches/search.json` | Search API endpoint |
| `boerneloppen_theme_store_id` (in `params`) | `12` | Which store to list |
| `CSV_FILENAME` | `/home/admina/Loppe/output.csv` | Output file (folder is created if missing) |
| `HEADERS` | `name, store, stand, price` | CSV columns |

## Notes

- The output path is hardcoded to the user `admina`.
- The file is opened in append mode: if an old `output.csv` is still there (e.g. `Loppe.sh` did not rename it), the new rows and a second header line are added to it.
- `requests.get` is called without a timeout, so a hanging connection blocks the script (and the cron job) indefinitely.
- `Loppe.sh` runs the script with `sudo`, which means the automatic `pip install requests` would install as root; installing `python3-requests` with apt beforehand avoids that.
- A failed page (non-200) ends the run quietly with whatever was fetched so far.
