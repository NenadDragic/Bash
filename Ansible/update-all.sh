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
