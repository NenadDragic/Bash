# Loppe.sh

Runs the Python script `~/Loppe/main.py`, renames its output `/home/admina/Loppe/output.csv` to a timestamped file, and gives all CSV files in that folder back to `admina`.

---

## Usage

```console
chmod +x Loppe.sh
./Loppe.sh
```

Prerequisites:

- `bash` (the dependency check uses `BASH_SOURCE` and `source`; it fails under `sh`)
- `sudo` and `python3`. If one is missing and the script runs in a terminal, it offers to install it with `apt-get`.
- The shared `lib/require_tools.sh`, found by walking up from the script's folder. This repo has no `lib` folder of its own, so the `lib` repo must be cloned next to it (for example `~/git/lib`).
- `~/Loppe/main.py` must exist and write `/home/admina/Loppe/output.csv`.
- A user that may run `sudo`.

---

## What the Script Does

### Step 1 – Dependency check

Walks up from the script's folder until it finds `lib/require_tools.sh`, sources it and requires `sudo` and `python3`. Exits 1 if the library is not found.

### Step 2 – Run the Python script

Runs `sudo python3 ~/Loppe/main.py`.

### Step 3 – Rename the output

If `/home/admina/Loppe/output.csv` exists, it is renamed to `/home/admina/Loppe/YYYY-MM-DD_HH-MM-SS.csv` and the new name is printed. Otherwise it prints `output.csv does not exist.`

### Step 4 – Fix ownership

Runs `sudo chown admina:admina /home/admina/Loppe/*.csv`.

---

## Notes

- `~/Loppe/main.py` uses the home folder of the user who runs the script, but the output paths are hardcoded to `/home/admina/Loppe`. Run it as `admina`, or change the paths.
- The timestamp is computed twice (once for `mv` and once for `echo`), so the printed name can be one second off from the real file name.
- If no CSV files exist, `chown` fails on the literal `*.csv`, but the script still finishes.
- A newer version with a different layout lives in [Devices/RaspberryPi/Admin/Loppe](https://github.com/NenadDragic/Devices/tree/main/RaspberryPi/Admin/Loppe).
