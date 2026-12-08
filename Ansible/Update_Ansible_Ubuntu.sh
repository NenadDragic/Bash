#!/usr/bin/env bash
# =============================================================================
# Update_Ansible_Ubuntu.sh – opdatér alle Ubuntu-maskiner med Ansible og tjek
# bagefter, at alt kom med. Kører update.yml og verify.yml i
# "Update - Ubuntu Server" og derefter "Update - Ubuntu Desktop".
#
# Brug:  ./Update_Ansible_Ubuntu.sh [valg] [argumenter til ansible-playbook]
#   ./Update_Ansible_Ubuntu.sh                   # opdatér alle, verify
#   ./Update_Ansible_Ubuntu.sh --limit host1     # kun én maskine
#   ./Update_Ansible_Ubuntu.sh --kun-server      # kun Ubuntu Server
#   ./Update_Ansible_Ubuntu.sh --kun-verify      # tjek kun status, opdatér intet
#
# Valg (alt andet sendes uændret videre til update.yml, fx --tags apt):
#   -n, --ingen-genstart   ingen genstart nogen steder
#       --genstart-alle    genstart alle, én ad gangen
#                          (-e genstart=nej|behov|alle virker også)
#       --desktop-aldrig-genstart
#                          desktops får altid genstart=nej, også når der
#                          er valgt genstart på kommandolinjen
#       --kun-server      kun "Update - Ubuntu Server"
#       --kun-desktop      kun "Update - Ubuntu Desktop"
#       --kun-verify       spring opdateringen over, kør kun verify.yml
#       --uden-verify      spring verify.yml over
#       --samme-password   spørg om sudo-password én gang og brug det til alle
#   -h, --help             vis denne hjælp
#
# Standard for genstart: servere genstartes ved behov (genstart=behov).
# Desktops genstartes aldrig af sig selv (genstart=nej), fordi nogen kan
# sidde ved dem. Et valg om genstart på kommandolinjen gælder for begge,
# medmindre --desktop-aldrig-genstart er givet (det gør update-all.sh).
#
# Ubuntu-maskinerne kræver sudo-password, og hver maskine har sin egen bruger.
# Scriptet spørger derfor om password pr. maskine én gang i starten, tjekker
# det, og kører derefter uden at spørge mere. Passwords ligger kun i
# hukommelsen. Ansible får dem fra et lille hjælpescript (i en privat mappe,
# slettes til sidst), der skriver miljøvariablen UBU_BECOME_PW – så de
# hverken skrives til disk eller ses på kommandolinjen i ps.
#
# --limit/-l og -v/-vv/-vvv gælder også for verify.yml.
# verify.yml springes over ved --check, --syntax-check og --list-*.
#
# Ansibles egen log (uden farvekoder) gemmes i ~/.local/state/ansible-update/.
# Logs ældre end 90 dage slettes. Ingen hostnavne her – repoet er offentligt.
#
# Exit-kode: 0 = alt gik godt, 1 = scriptet stoppede, 2 = en eller flere
# maskiner fejlede, 4 = en eller flere kunne ikke nås eller fik forkert password.
# =============================================================================

set -uo pipefail

if [[ -t 1 ]]; then
  CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'
  BOLD='\033[1m'; RESET='\033[0m'
else
  CYAN=''; GREEN=''; YELLOW=''; RED=''; BOLD=''; RESET=''
fi

SCRIPT="$(readlink -f "$0")"
ROOT="$(dirname "$SCRIPT")"

section() { echo -e "\n${CYAN}${BOLD}══════════════════════════════════════════${RESET}"
            echo -e "${CYAN}${BOLD}  $1${RESET}"
            echo -e "${CYAN}${BOLD}══════════════════════════════════════════${RESET}"; }
fejl()    { echo -e "${RED}✘ $*${RESET}" >&2; exit 1; }
usage()   { sed -n '3,/^# =====/{/^# =====/d;s/^# \{0,1\}//;p;}' "$SCRIPT"; }

# ---------------------------------------------------------------- argumenter
GENSTART=""            # tom = standard pr. mappe (server: behov, desktop: nej)
DESKTOP_NEJ=false      # true = desktops genstartes aldrig, uanset GENSTART
RUN_UPDATE=true
RUN_VERIFY=true
SAMME_PW=false
FOLDERS=("Update - Ubuntu Server" "Update - Ubuntu Desktop")
UPDATE_ARGS=()
VERIFY_ARGS=()
LIMIT_ARGS=()

while (( $# )); do
  case "$1" in
    -n|--ingen-genstart) GENSTART=nej ;;
    --genstart-alle)     GENSTART=alle ;;
    --desktop-aldrig-genstart) DESKTOP_NEJ=true ;;
    --kun-server)       FOLDERS=("Update - Ubuntu Server") ;;
    --kun-desktop)       FOLDERS=("Update - Ubuntu Desktop") ;;
    --kun-verify)        RUN_UPDATE=false ;;
    --uden-verify)       RUN_VERIFY=false ;;
    --samme-password)    SAMME_PW=true ;;
    -h|--help)           usage; exit 0 ;;
    -l|--limit)
      [[ $# -ge 2 ]] || fejl "$1 kræver et argument, fx $1 host1"
      LIMIT_ARGS+=("$1" "$2"); shift ;;
    --limit=*|-l?*)
      LIMIT_ARGS+=("$1") ;;
    -K|--ask-become-pass|--become-password-file|--become-pass-file)
      fejl "$1 bruges ikke her – scriptet spørger selv om sudo-password pr. maskine" ;;
    -v|-vv|-vvv|-vvvv|--verbose)
      UPDATE_ARGS+=("$1"); VERIFY_ARGS+=("$1") ;;
    -e|--extra-vars)     # -e genstart=… styres af scriptet, så overskriften passer
      [[ $# -ge 2 ]] || fejl "$1 kræver et argument"
      if [[ "$2" =~ ^genstart=(nej|behov|alle)$ ]]; then GENSTART=${BASH_REMATCH[1]}
      else UPDATE_ARGS+=("$1" "$2"); fi
      shift ;;
    -C|--check|--syntax-check|--list-hosts|--list-tasks|--list-tags)
      UPDATE_ARGS+=("$1"); RUN_VERIFY=false ;;
    *)
      UPDATE_ARGS+=("$1") ;;
  esac
  shift
done

$RUN_UPDATE || $RUN_VERIFY || fejl "--kun-verify og --uden-verify sammen giver intet at køre"

# ---------------------------------------------------------------- forudsætninger
(( EUID != 0 )) || fejl "Kør ikke scriptet med sudo. Ansible skal bruge din egen SSH-nøgle; root på maskinerne klares af become."
for t in ansible ansible-playbook flock; do
  command -v "$t" >/dev/null 2>&1 || fejl "$t mangler (ansible: sudo apt install ansible)"
done
[[ -t 0 ]] || fejl "Scriptet skal køres i en terminal, fordi det spørger om sudo-password"

# Hosts pr. mappe (efter --limit). sed læser hele output, så ansible ikke får SIGPIPE.
declare -A HOSTS=()
TOTAL=0
for d in "${FOLDERS[@]}"; do
  dir="$ROOT/$d"
  [[ -d "$dir" ]] || fejl "Mappen findes ikke: $dir"
  for f in ansible.cfg update.yml verify.yml; do
    [[ -f "$dir/$f" ]] || fejl "$f mangler i $dir"
  done
  if [[ ! -f "$dir/inventory.ini" ]]; then
    echo -e "${YELLOW}⏭  $d: inventory.ini mangler – springes over${RESET}"; continue
  fi
  list=$(cd "$dir" && ansible all --list-hosts "${LIMIT_ARGS[@]}" 2>/dev/null | sed -n '2,$s/^ \+//p')
  HOSTS[$d]="$list"
  (( TOTAL += $(grep -c . <<<"$list") ))
done
if (( TOTAL == 0 )); then
  (( ${#LIMIT_ARGS[@]} )) && fejl "Ingen hosts i Ubuntu-mapperne matcher ${LIMIT_ARGS[*]}"
  fejl "Ingen hosts i Ubuntu-mappernes inventory.ini"
fi

LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/ansible-update"
mkdir -p "$LOG_DIR" || fejl "Kan ikke oprette $LOG_DIR"

# Kun én kørsel ad gangen – to samtidige apt-kørsler på samme maskine fejler på apt-låsen
exec 9>"$LOG_DIR/ubuntu.lock"
flock -n 9 || fejl "Update_Ansible_Ubuntu.sh kører allerede"

find "$LOG_DIR" -maxdepth 1 -name 'ubuntu-*.log' -mtime +90 -delete 2>/dev/null
LOG="$LOG_DIR/ubuntu-$(date +%Y%m%d-%H%M%S).log"
export ANSIBLE_LOG_PATH="$LOG"

# ---------------------------------------------------------------- passwords
# Ansible kører en eksekverbar --become-password-file og læser stdout.
# (En pipe via <(...) virker ikke: Ansible slår stien op og finder den ikke.)
PWDIR=$(mktemp -d) || fejl "mktemp fejlede"
trap 'rm -rf "$PWDIR"' EXIT
PWHELPER="$PWDIR/become-pw.sh"
printf '#!/bin/sh\nprintf "%%s\\n" "$UBU_BECOME_PW"\n' > "$PWHELPER"
chmod 700 "$PWHELPER"

declare -A PW=()
declare -A SKIP=()       # host -> grund
FAELLES_PW=""

pw_ok() {  # $1 mappe, $2 host, $3 password – exit 0 hvis sudo virker
  (cd "$ROOT/$1" && UBU_BECOME_PW="$3" ANSIBLE_LOG_PATH=/dev/null ansible "$2" -b \
     -m ansible.builtin.command -a true --become-password-file "$PWHELPER" >/dev/null 2>&1)
}

section "Sudo-password – ${TOTAL} maskine(r)"
for d in "${FOLDERS[@]}"; do
  while read -r h <&3; do
    [[ -n "$h" ]] || continue
    if ! (cd "$ROOT/$d" && ANSIBLE_LOG_PATH=/dev/null ansible "$h" -m ansible.builtin.ping >/dev/null 2>&1); then
      SKIP[$h]="kunne ikke nås (slukket eller uden net?)"
      echo -e "  ${RED}✘${RESET}  $h: ${SKIP[$h]}"; continue
    fi
    ok=false
    if [[ -n "$FAELLES_PW" ]] && pw_ok "$d" "$h" "$FAELLES_PW"; then
      PW[$h]="$FAELLES_PW"; ok=true
    fi
    for forsoeg in 1 2 3; do
      $ok && break
      read -rsp "  sudo-password for $h: " p </dev/tty; echo
      if pw_ok "$d" "$h" "$p"; then
        PW[$h]="$p"; ok=true
        $SAMME_PW && FAELLES_PW="$p"
      else
        echo -e "  ${YELLOW}⚠${RESET}  forkert password (forsøg $forsoeg af 3)"
      fi
    done
    unset p
    if $ok; then echo -e "  ${GREEN}✔${RESET}  $h: sudo OK"
    else SKIP[$h]="forkert sudo-password 3 gange"; echo -e "  ${RED}✘${RESET}  $h: ${SKIP[$h]}"; fi
  done 3<<<"${HOSTS[$d]}"
done
unset FAELLES_PW

# ---------------------------------------------------------------- kørsel
START=$(date +%s)
declare -a RESULT=()
RC_MAX=0
bump() { (( $1 > RC_MAX )) && RC_MAX=$1; }

for d in "${FOLDERS[@]}"; do
  [[ -n "${HOSTS[$d]:-}" ]] || continue
  if [[ "$d" == *Desktop* ]] && $DESKTOP_NEJ; then g=nej
  elif [[ -n "$GENSTART" ]]; then g=$GENSTART
  elif [[ "$d" == *Desktop* ]]; then g=nej
  else g=behov; fi

  while read -r h <&3; do
    [[ -n "$h" ]] || continue
    if [[ -n "${SKIP[$h]:-}" ]]; then
      RESULT+=("${RED}✘${RESET}  $h: sprunget over – ${SKIP[$h]}"); bump 4; continue
    fi
    rc_u=0; rc_v=0; linje="$h:"
    if $RUN_UPDATE; then
      section "$h – opdatering (${d#Update - }, genstart=$g)"
      (cd "$ROOT/$d" && UBU_BECOME_PW="${PW[$h]}" ansible-playbook update.yml --limit "$h" \
         -e "genstart=$g" --become-password-file "$PWHELPER" "${UPDATE_ARGS[@]}")
      rc_u=$?
      case $rc_u in 0) linje+=" update ✔" ;; 99) linje+=" update afbrudt" ;; *) linje+=" update ✘ (exit $rc_u)" ;; esac
      bump "$rc_u"
      [[ $rc_u == 99 ]] && { RESULT+=("${YELLOW}⏹${RESET}  $linje"); break 2; }
    fi
    if $RUN_VERIFY; then
      case $rc_u in
        1|5|250) linje+=", verify sprunget over" ;;
        *)
          section "$h – verify"
          (cd "$ROOT/$d" && UBU_BECOME_PW="${PW[$h]}" ansible-playbook verify.yml --limit "$h" \
             --become-password-file "$PWHELPER" "${VERIFY_ARGS[@]}")
          rc_v=$?
          case $rc_v in 0) linje+=" verify kørt" ;; *) linje+=" verify ✘ (exit $rc_v)" ;; esac
          bump "$rc_v" ;;
      esac
    fi
    if (( rc_u == 0 && rc_v == 0 )); then RESULT+=("${GREEN}✔${RESET}  $linje")
    else RESULT+=("${RED}✘${RESET}  $linje"); fi
  done 3<<<"${HOSTS[$d]}"
done
unset PW

# ---------------------------------------------------------------- resultat
ELAPSED=$(( $(date +%s) - START ))
section "Samlet resultat"
for r in "${RESULT[@]}"; do echo -e "  $r"; done
echo -e "\n  ${BOLD}Varighed:${RESET} $((ELAPSED / 60))m $((ELAPSED % 60))s"
echo -e "  ${BOLD}Log:${RESET}      $LOG"
echo -e "  ✔/✘ ovenfor = om playbooks kørte. Om alt er opdateret står i verify-oversigterne."

(( RC_MAX == 0 )) && exit 0
(( RC_MAX == 4 )) && exit 4
(( RC_MAX == 99 )) && exit 99
exit 2
