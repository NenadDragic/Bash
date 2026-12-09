# Update All Machine Types - update-all.sh

This script runs the Ansible "Total Update" playbook for every machine type, one folder at a time, and prints a combined result at the end. See [README.md](README.md) for the whole Ansible setup.

## How it works

1. Changes to its own folder (resolved through symlinks), so it can be started from anywhere.
2. Goes through the folders in a fixed order: `Update - RPI`, `Update - Ubuntu Server`, `Update - Ubuntu Desktop`, `Update - Debian Laptop`.
3. Skips a folder if it is named in the `SKIP` environment variable, if it has no `update.yml`, or if `ansible all --list-hosts` reports no hosts for it (empty `inventory.ini`).
4. Otherwise prints a section header with the host count and runs `ansible-playbook update.yml` inside the folder, passing on all arguments given to the script.
   `Update - RPI` is run through [Update_Ansible_RPI.sh](Update_Ansible_RPI.md) instead, which checks sudo on each Pi first and asks for a password only where sudo needs one. It gets `--uden-verify`, `-n` unless a `genstart=` value was given (so the default stays "no reboot"), and all other arguments except `-K`/`--ask-become-pass`.
   The two Ubuntu folders are the exception: they are collected and run together through [Update_Ansible_Ubuntu.sh](Update_Ansible_Ubuntu.md) just before the laptop, because every Ubuntu machine has its own sudo password. The wrapper asks for those passwords per machine when it starts. It gets:
   - `--uden-verify`, like the other folders, which do not run `verify.yml` either,
   - `-n` unless a `genstart=` value was given, so "no reboot" applies to Ubuntu too (the wrapper's own default would reboot servers),
   - `--desktop-aldrig-genstart`, so Ubuntu Desktop machines (for example Education) are never rebooted from here, even with `-e genstart=behov` or `alle`; someone may be using them,
   - `--kun-server` or `--kun-desktop` when only one of the two folders has hosts or is not skipped,
   - all other arguments except `-K`/`--ask-become-pass`, which the wrapper refuses because it asks for passwords itself.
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
- Sudo passwords are asked for at the start of each step: first for the Pis that need one (none while they still have NOPASSWD sudo), then for the Ubuntu machines after the Pis are done. Stay at the terminal until the Ubuntu step has started.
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
# Raspberry Pi køres via Update_Ansible_RPI.sh, som selv tjekker sudo pr. Pi
# og kun spørger om password, hvor sudo ikke er sat op uden (NOPASSWD).
# Uden -e genstart=… får den -n, så "ingen genstart" også gælder Pi'erne.
# Ubuntu Server og Ubuntu Desktop køres samlet via Update_Ansible_Ubuntu.sh,
# fordi hver Ubuntu-maskine har sit eget sudo-password. Den spørger om dem
# pr. maskine, når den starter. Uden -e genstart=… får den -n, så "ingen
# genstart" også gælder Ubuntu; -K fjernes, fordi wrapperen selv spørger.
# Ubuntu Desktop (fx Education) genstartes aldrig herfra – heller ikke med
# -e genstart=behov|alle – fordi nogen kan sidde ved dem. Wrapperen får
# derfor altid --desktop-aldrig-genstart.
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
UBUNTU_WRAPPER="./Update_Ansible_Ubuntu.sh"
RPI_WRAPPER="./Update_Ansible_RPI.sh"
declare -a RESULT=()
declare -a UBUNTU_RUN=()   # Ubuntu-mapper med hosts, køres samlet
START=$(date +%s)

host_count() {  # $1 = mappe
  local c
  c=$(cd "$1" && ANSIBLE_BECOME_ASK_PASS=False ansible all --list-hosts 2>/dev/null | head -1 | grep -o '[0-9]\+')
  echo "${c:-0}"
}

run_ubuntu() {  # kør de indsamlede Ubuntu-mapper via wrapperen
  (( ${#UBUNTU_RUN[@]} )) || return 0
  local args=() a genstart=false label
  for a in "$@"; do
    case "$a" in
      -K|--ask-become-pass) ;;                       # wrapperen spørger selv
      *) [[ "$a" =~ ^genstart= ]] && genstart=true; args+=("$a") ;;
    esac
  done
  $genstart || args=(-n "${args[@]}")
  (( ${#UBUNTU_RUN[@]} == 1 )) && case "${UBUNTU_RUN[0]}" in
    *Server*)  args=(--kun-server  "${args[@]}") ;;
    *Desktop*) args=(--kun-desktop "${args[@]}") ;;
  esac
  label=$(IFS=+; echo "${UBUNTU_RUN[*]}")
  label=${label//Update - /}
  section "Ubuntu (${label}) – via Update_Ansible_Ubuntu.sh"
  if [[ ! -x "$UBUNTU_WRAPPER" ]]; then
    RESULT+=("${RED}✘${RESET}  Ubuntu: $UBUNTU_WRAPPER mangler eller er ikke eksekverbar"); return
  fi
  "$UBUNTU_WRAPPER" --uden-verify --desktop-aldrig-genstart "${args[@]}"
  local rc=$?
  case $rc in
    0) RESULT+=("${GREEN}✔${RESET}  Ubuntu (${label}): se oversigten ovenfor") ;;
    4) RESULT+=("${RED}✘${RESET}  Ubuntu (${label}): en eller flere kunne ikke nås eller fik forkert password (exit 4)") ;;
    *) RESULT+=("${RED}✘${RESET}  Ubuntu (${label}): fejlede (exit $rc) – se output ovenfor") ;;
  esac
}

run_rpi() {  # $1 = antal hosts, resten = argumenter til ansible-playbook
  local n=$1 args=() a genstart=false
  shift
  for a in "$@"; do
    case "$a" in
      -K|--ask-become-pass) ;;                       # wrapperen spørger selv
      *) [[ "$a" =~ ^genstart= ]] && genstart=true; args+=("$a") ;;
    esac
  done
  $genstart || args=(-n "${args[@]}")
  section "Update - RPI  (${n} host(s)) – via Update_Ansible_RPI.sh"
  if [[ ! -x "$RPI_WRAPPER" ]]; then
    RESULT+=("${RED}✘${RESET}  Update - RPI: $RPI_WRAPPER mangler eller er ikke eksekverbar"); return
  fi
  "$RPI_WRAPPER" --uden-verify "${args[@]}"
  local rc=$?
  case $rc in
    0) RESULT+=("${GREEN}✔${RESET}  Update - RPI: ${n} host(s) – se oversigten ovenfor") ;;
    4) RESULT+=("${RED}✘${RESET}  Update - RPI: en eller flere kunne ikke nås eller fik forkert password (exit 4)") ;;
    *) RESULT+=("${RED}✘${RESET}  Update - RPI: fejlede (exit $rc) – se output ovenfor") ;;
  esac
}

for d in "${FOLDERS[@]}"; do
  if [[ -n "${SKIP:-}" && "|${SKIP}|" == *"|${d}|"* ]]; then
    RESULT+=("${YELLOW}⏭${RESET}  ${d}: sprunget over (SKIP)"); continue
  fi
  [[ -f "$d/update.yml" ]] || { RESULT+=("${YELLOW}⏭${RESET}  ${d}: mangler update.yml"); continue; }

  count=$(host_count "$d")
  if [[ "${count:-0}" -eq 0 ]]; then
    RESULT+=("${YELLOW}⏭${RESET}  ${d}: ingen hosts i inventory.ini"); continue
  fi

  # Ubuntu-mapperne samles og køres via wrapperen, før laptoppen tages
  if [[ "$d" == "Update - Ubuntu "* ]]; then
    UBUNTU_RUN+=("$d"); continue
  fi
  [[ "$d" == "Update - Debian Laptop" ]] && { run_ubuntu "$@"; UBUNTU_RUN=(); }
  if [[ "$d" == "Update - RPI" ]]; then run_rpi "$count" "$@"; continue; fi

  section "${d}  (${count} host(s))"
  if (cd "$d" && ansible-playbook update.yml "$@"); then
    RESULT+=("${GREEN}✔${RESET}  ${d}: ${count} host(s) – se oversigten ovenfor")
  else
    RESULT+=("${RED}✘${RESET}  ${d}: ansible-playbook fejlede (exit $?) – se output ovenfor")
  fi
done

run_ubuntu "$@"   # hvis laptoppen blev sprunget over

ELAPSED=$(( $(date +%s) - START ))
section "Samlet resultat"
for r in "${RESULT[@]}"; do echo -e "  $r"; done
echo -e "\n  ${BOLD}Varighed:${RESET} $((ELAPSED / 60))m $((ELAPSED % 60))s"
```
