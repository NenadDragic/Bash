#!/usr/bin/env bash
# =============================================================================
# Update_Ansible_RPI.sh – opdatér alle Raspberry Pi'er med Ansible og tjek
# bagefter, at alt kom med. Kører update.yml og verify.yml i "Update - RPI".
#
# Brug:  ./Update_Ansible_RPI.sh [valg] [argumenter til ansible-playbook]
#   ./Update_Ansible_RPI.sh                  # opdatér alle, genstart ved behov, verify
#   ./Update_Ansible_RPI.sh -n               # opdatér uden genstart
#   ./Update_Ansible_RPI.sh --limit pi1      # kun én Pi
#   ./Update_Ansible_RPI.sh --kun-verify     # tjek kun status, opdatér intet
#
# Valg (alt andet sendes uændret videre til update.yml, fx --tags apt):
#   -n, --ingen-genstart   ingen genstart (standard: genstart=behov)
#       --genstart-alle    genstart alle Pi'er, én ad gangen
#                          (-e genstart=nej|behov|alle virker også)
#       --kun-verify       spring opdateringen over, kør kun verify.yml
#       --uden-verify      spring verify.yml over
#       --samme-password   brug det første sudo-password til alle Pi'er,
#                          hvor det virker (spørg kun igen, hvor det ikke gør)
#   -h, --help             vis denne hjælp
#
# Sudo: før kørslen tjekkes hver Pi. Virker "sudo -n" (NOPASSWD), spørges der
# ikke. Ellers spørges der om sudo-password én gang pr. Pi (3 forsøg), og det
# tjekkes. En Pi, der ikke kan nås eller får forkert password 3 gange, tages
# ud af kørslen. Passwords ligger kun i hukommelsen: hver Pi's password lægges
# i miljøvariablen BECOME_PW_<host> for ansible-playbook, og
# ansible_become_password slår det op pr. host – så alle Pi'er stadig køres i
# ét kald (genstart én ad gangen), uden at noget skrives til disk eller ses
# på kommandolinjen i ps.
#
# --limit/-l og -v/-vv/-vvv gælder også for verify.yml. -K bruges ikke.
# verify.yml springes over ved --check, --syntax-check og --list-*.
#
# Ansibles egen log (uden farvekoder) gemmes i ~/.local/state/ansible-update/.
# Logs ældre end 90 dage slettes. Ingen hostnavne her – repoet er offentligt.
#
# Exit-kode: 0 = alt gik godt. Ellers ansible-playbooks kode, fx
#   2 = en eller flere Pi'er fejlede, 4 = en eller flere kunne ikke nås.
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
RPI_DIR="$ROOT/Update - RPI"

section() { echo -e "\n${CYAN}${BOLD}══════════════════════════════════════════${RESET}"
            echo -e "${CYAN}${BOLD}  $1${RESET}"
            echo -e "${CYAN}${BOLD}══════════════════════════════════════════${RESET}"; }
fejl()    { echo -e "${RED}✘ $*${RESET}" >&2; exit 1; }
usage()   { sed -n '3,/^# =====/{/^# =====/d;s/^# \{0,1\}//;p;}' "$SCRIPT"; }

resultat() {  # $1 = playbook, $2 = exit-kode
  case $2 in
    0)  echo -e "  ${GREEN}✔${RESET}  $1: gennemført – se oversigten ovenfor" ;;
    2)  echo -e "  ${RED}✘${RESET}  $1: en eller flere Pi'er fejlede (exit 2)" ;;
    4)  echo -e "  ${RED}✘${RESET}  $1: en eller flere Pi'er kunne ikke nås (exit 4)" ;;
    99) echo -e "  ${YELLOW}⏹${RESET}  $1: afbrudt (Ctrl+C)" ;;
    *)  echo -e "  ${RED}✘${RESET}  $1: stoppede med fejl (exit $2)" ;;
  esac
}

# ---------------------------------------------------------------- argumenter
GENSTART=behov
RUN_UPDATE=true
RUN_VERIFY=true
SAMME_PW=false
UPDATE_ARGS=()
VERIFY_ARGS=()
LIMIT_PAT=""           # --limit samles her og gives til alle kald til sidst

while (( $# )); do
  case "$1" in
    -n|--ingen-genstart) GENSTART=nej ;;
    --genstart-alle)     GENSTART=alle ;;
    --kun-verify)        RUN_UPDATE=false ;;
    --uden-verify)       RUN_VERIFY=false ;;
    --samme-password)    SAMME_PW=true ;;
    -h|--help)           usage; exit 0 ;;
    -l|--limit)
      [[ $# -ge 2 ]] || fejl "$1 kræver et argument, fx $1 pi1"
      LIMIT_PAT="$2"; shift ;;
    --limit=*) LIMIT_PAT="${1#--limit=}" ;;
    -l?*)      LIMIT_PAT="${1#-l}" ;;
    -K|--ask-become-pass|--become-password-file|--become-pass-file)
      fejl "$1 bruges ikke her – scriptet spørger selv om sudo-password pr. Pi, hvor det er nødvendigt" ;;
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
(( EUID != 0 )) || fejl "Kør ikke scriptet med sudo. Ansible skal bruge din egen SSH-nøgle; root på Pi'erne klares af become."
for t in ansible ansible-playbook flock; do
  command -v "$t" >/dev/null 2>&1 || fejl "$t mangler (ansible: sudo apt install ansible)"
done

cd "$RPI_DIR" 2>/dev/null || fejl "Mappen findes ikke: $RPI_DIR"
[[ -f inventory.ini ]] || fejl "inventory.ini mangler. Første gang: cd \"$RPI_DIR\" && cp inventory.ini.example inventory.ini – og udfyld."
for f in update.yml verify.yml; do
  [[ -f "$f" ]] || fejl "$f mangler i $RPI_DIR"
done

# Hosts efter --limit. sed læser hele output, så ansible ikke får SIGPIPE.
LIMIT_ARGS=()
[[ -n "$LIMIT_PAT" ]] && LIMIT_ARGS=(--limit "$LIMIT_PAT")
mapfile -t HOSTS < <(ansible all --list-hosts "${LIMIT_ARGS[@]}" 2>/dev/null | sed -n '2,$s/^ \+//p')
COUNT=${#HOSTS[@]}
if (( COUNT == 0 )); then
  [[ -n "$LIMIT_PAT" ]] && fejl "Ingen hosts i inventory.ini matcher --limit $LIMIT_PAT"
  fejl "Ingen hosts i $RPI_DIR/inventory.ini"
fi

LOG_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/ansible-update"
mkdir -p "$LOG_DIR" || fejl "Kan ikke oprette $LOG_DIR"

# Kun én kørsel ad gangen – to samtidige apt-kørsler på samme Pi fejler på apt-låsen
exec 9>"$LOG_DIR/rpi.lock"
flock -n 9 || fejl "Update_Ansible_RPI.sh kører allerede"

find "$LOG_DIR" -maxdepth 1 -name 'rpi-*.log' -mtime +90 -delete 2>/dev/null
LOG="$LOG_DIR/rpi-$(date +%Y%m%d-%H%M%S).log"
export ANSIBLE_LOG_PATH="$LOG"

# ---------------------------------------------------------------- sudo
# ansible_become_password slås op pr. host i miljøvariablen BECOME_PW_<host>
# (tegn uden for A-Z, a-z, 0-9 bliver til _). Tom = sudo uden password.
# shellcheck disable=SC2016  # {{ }} er Jinja, ikke shell
BECOME_EXTRA='ansible_become_password={{ lookup("ansible.builtin.env", "BECOME_PW_" ~ (inventory_hostname | regex_replace("[^A-Za-z0-9]", "_"))) }}'
pw_var() { echo "BECOME_PW_${1//[^A-Za-z0-9]/_}"; }

pw_ok() {  # $1 host, $2 password – exit 0 hvis sudo virker med det password
  env "$(pw_var "$1")=$2" ANSIBLE_LOG_PATH=/dev/null ansible "$1" -b \
    -m ansible.builtin.command -a true -e "$BECOME_EXTRA" >/dev/null 2>&1
}

declare -a SKIP_HOSTS=()
FAELLES_PW=""
section "Sudo – ${COUNT} Pi(er)"
for h in "${HOSTS[@]}"; do
  if ! ANSIBLE_LOG_PATH=/dev/null ansible "$h" -m ansible.builtin.ping >/dev/null 2>&1; then
    echo -e "  ${RED}✘${RESET}  $h: kunne ikke nås (slukket eller uden net?) – tages ud"
    SKIP_HOSTS+=("$h"); continue
  fi
  # sudo -n spørger aldrig og tæller ikke som et forkert password-forsøg
  if ANSIBLE_LOG_PATH=/dev/null ansible "$h" -m ansible.builtin.command -a "sudo -n true" >/dev/null 2>&1; then
    export "$(pw_var "$h")="
    echo -e "  ${GREEN}✔${RESET}  $h: sudo uden password (NOPASSWD)"; continue
  fi
  ok=false
  if [[ -n "$FAELLES_PW" ]] && pw_ok "$h" "$FAELLES_PW"; then
    export "$(pw_var "$h")=$FAELLES_PW"; ok=true
  fi
  for forsoeg in 1 2 3; do
    $ok && break
    [[ -t 0 ]] || fejl "$h kræver sudo-password, men scriptet kører ikke i en terminal"
    read -rsp "  sudo-password for $h: " p </dev/tty; echo
    if pw_ok "$h" "$p"; then
      export "$(pw_var "$h")=$p"; ok=true
      $SAMME_PW && FAELLES_PW="$p"
    else
      echo -e "  ${YELLOW}⚠${RESET}  forkert password (forsøg $forsoeg af 3)"
    fi
  done
  unset p
  if $ok; then echo -e "  ${GREEN}✔${RESET}  $h: sudo OK"
  else echo -e "  ${RED}✘${RESET}  $h: forkert sudo-password 3 gange – tages ud"; SKIP_HOSTS+=("$h"); fi
done
unset FAELLES_PW

if (( ${#SKIP_HOSTS[@]} )); then
  (( ${#SKIP_HOSTS[@]} == COUNT )) && fejl "Ingen Pi'er tilbage at køre på"
  LIMIT_PAT="${LIMIT_PAT:-all}"
  for h in "${SKIP_HOSTS[@]}"; do LIMIT_PAT+=":!$h"; done
fi
RUN_ARGS=(-e "$BECOME_EXTRA")
[[ -n "$LIMIT_PAT" ]] && RUN_ARGS+=(--limit "$LIMIT_PAT")
COUNT=$(( COUNT - ${#SKIP_HOSTS[@]} ))

# ---------------------------------------------------------------- kørsel
START=$(date +%s)
RC_UPDATE=0
RC_VERIFY=0

if $RUN_UPDATE; then
  section "Opdatering – ${COUNT} Pi(er), genstart=${GENSTART}"
  ansible-playbook update.yml -e "genstart=${GENSTART}" "${RUN_ARGS[@]}" "${UPDATE_ARGS[@]}"
  RC_UPDATE=$?
fi

VERIFY_SKIPPED=""
if $RUN_VERIFY; then
  case $RC_UPDATE in
    1|5|99|250)   # ansible-playbook selv stoppede (fejl, forkerte valg, Ctrl+C)
      VERIFY_SKIPPED="update.yml stoppede med exit ${RC_UPDATE}" ;;
    *)
      section "Verify – er alt opdateret?"
      ansible-playbook verify.yml "${RUN_ARGS[@]}" "${VERIFY_ARGS[@]}"
      RC_VERIFY=$? ;;
  esac
fi

# ---------------------------------------------------------------- resultat
ELAPSED=$(( $(date +%s) - START ))
section "Samlet resultat"
$RUN_UPDATE && resultat "update.yml" "$RC_UPDATE"
if $RUN_VERIFY; then
  if [[ -n "$VERIFY_SKIPPED" ]]; then
    echo -e "  ${YELLOW}⏭${RESET}  verify.yml: sprunget over – ${VERIFY_SKIPPED}"
  else
    resultat "verify.yml" "$RC_VERIFY"
  fi
fi
for h in "${SKIP_HOSTS[@]}"; do
  echo -e "  ${RED}✘${RESET}  $h: sprunget over (kunne ikke nås eller forkert sudo-password)"
done
echo -e "\n  ${BOLD}Varighed:${RESET} $((ELAPSED / 60))m $((ELAPSED % 60))s"
echo -e "  ${BOLD}Log:${RESET}      $LOG"

(( RC_UPDATE != 0 )) && exit "$RC_UPDATE"
(( RC_VERIFY != 0 )) && exit "$RC_VERIFY"
(( ${#SKIP_HOSTS[@]} )) && exit 4
exit 0
