# Update All Machine Types - update-all.sh

This script runs the Ansible "Total Update" playbook for every machine type, one folder at a time, and prints a combined result at the end. See [README.md](README.md) for the whole Ansible setup.

## How it works

1. Changes to its own folder (resolved through symlinks), so it can be started from anywhere.
2. Goes through the folders in a fixed order: `Update - RPI`, `Update - Ubuntu Server`, `Update - Ubuntu Desktop`, `Update - Debian Laptop`.
3. Skips a folder if it is named in the `SKIP` environment variable, if it has no `update.yml`, or if `ansible all --list-hosts` reports no hosts for it (empty `inventory.ini`).
4. Otherwise prints a section header with the host count and runs `ansible-playbook update.yml` inside the folder, passing on all arguments given to the script.
5. Records success or failure per folder, and finally prints the list of results and the total duration.

## Usage

```shell
./update-all.sh                      # update everything, no reboot
./update-all.sh -e genstart=behov    # update, and reboot the machines that need it
./update-all.sh --check              # dry run
SKIP="Update - Debian Laptop" ./update-all.sh    # skip one folder (several: separate with |)
```

Requires `ansible` and `ansible-playbook`, and a filled-in `inventory.ini` in each folder that should run.

## Notes

- The laptop folder is run last; it asks for the sudo password and is never rebooted from here.
- A failing playbook does not stop the script: the remaining folders still run, and the failure is shown in the final list.
- The script always exits 0, even if a playbook failed - read the summary.
- Output is in Danish.

```shell
#!/usr/bin/env bash
# =============================================================================
# update-all.sh – kør Total Update for alle maskintyper, én mappe ad gangen.
#
# Brug:  ./update-all.sh [argumenter til ansible-playbook]
#   ./update-all.sh                    # opdatér alt, ingen genstart
#   ./update-all.sh -e genstart=behov  # opdatér + genstart dem, der har brug for det
#   ./update-all.sh --check            # tør kørsel
#
# Rækkefølge: Raspberry Pi → Ubuntu Server → Ubuntu Desktop → Debian-laptop.
# Mapper uden hosts i inventory.ini springes over. Laptoppen tages sidst,
# spørger om sudo-password og genstartes aldrig herfra.
# Sæt SKIP="Update - Debian Laptop" (eller flere, adskilt af |) for at springe mapper over.
# =============================================================================

set -uo pipefail

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'
BOLD='\033[1m'; RESET='\033[0m'
section() { echo -e "\n${CYAN}${BOLD}══════════════════════════════════════════${RESET}"
            echo -e "${CYAN}${BOLD}  $1${RESET}"
            echo -e "${CYAN}${BOLD}══════════════════════════════════════════${RESET}"; }

cd "$(dirname "$(readlink -f "$0")")" || exit 1

FOLDERS=("Update - RPI" "Update - Ubuntu Server" "Update - Ubuntu Desktop" "Update - Debian Laptop")
declare -a RESULT=()
START=$(date +%s)

for d in "${FOLDERS[@]}"; do
  if [[ -n "${SKIP:-}" && "|${SKIP}|" == *"|${d}|"* ]]; then
    RESULT+=("${YELLOW}⏭${RESET}  ${d}: sprunget over (SKIP)"); continue
  fi
  [[ -f "$d/update.yml" ]] || { RESULT+=("${YELLOW}⏭${RESET}  ${d}: mangler update.yml"); continue; }

  count=$(cd "$d" && ANSIBLE_BECOME_ASK_PASS=False ansible all --list-hosts 2>/dev/null | head -1 | grep -o '[0-9]\+' || echo 0)
  if [[ "${count:-0}" -eq 0 ]]; then
    RESULT+=("${YELLOW}⏭${RESET}  ${d}: ingen hosts i inventory.ini"); continue
  fi

  section "${d}  (${count} host(s))"
  if (cd "$d" && ansible-playbook update.yml "$@"); then
    RESULT+=("${GREEN}✔${RESET}  ${d}: ${count} host(s) – se oversigten ovenfor")
  else
    RESULT+=("${RED}✘${RESET}  ${d}: ansible-playbook fejlede (exit $?) – se output ovenfor")
  fi
done

ELAPSED=$(( $(date +%s) - START ))
section "Samlet resultat"
for r in "${RESULT[@]}"; do echo -e "  $r"; done
echo -e "\n  ${BOLD}Varighed:${RESET} $((ELAPSED / 60))m $((ELAPSED % 60))s"
```
