# Update All Raspberry Pis - Update_Ansible_RPI.sh

This script updates every Raspberry Pi in `Update - RPI/inventory.ini` with Ansible, then runs `verify.yml` to check that everything was updated, and prints a combined result. See [README.md](README.md) for the whole Ansible setup.

## How it works

1. Reads its options (see the table below). Anything it does not recognise is passed on unchanged to `ansible-playbook update.yml`.
2. Stops with an error if:
   - it is run as root (Ansible must use your own SSH key; root on the Pis is handled by `become`),
   - `ansible`, `ansible-playbook` or `flock` is missing,
   - the folder `Update - RPI` next to the script, its `inventory.ini`, `update.yml` or `verify.yml` is missing,
   - no hosts in `inventory.ini` match (also after `--limit`).
3. Takes a lock with `flock` on `~/.local/state/ansible-update/rpi.lock`, so only one run can happen at a time (two `apt` runs on the same Pi would fail on the apt lock).
4. Deletes its own logs older than 90 days and sets `ANSIBLE_LOG_PATH` to a new log `~/.local/state/ansible-update/rpi-YYYYMMDD-HHMMSS.log`.
5. Checks sudo on every Pi (after `--limit`):
   - a Pi that does not answer `ping` is taken out of the run,
   - if `sudo -n true` works (NOPASSWD), it does not ask,
   - otherwise it asks for that Pi's sudo password (3 tries) and checks it with an ad-hoc `become` command. With `--samme-password`, the first working password is tried on the next Pis before asking. A Pi with a wrong password 3 times is taken out.

   Each password is put in the environment variable `BECOME_PW_<host>` (characters other than letters and digits become `_`) for the Ansible processes, and both playbooks get `-e ansible_become_password={{ lookup("ansible.builtin.env", "BECOME_PW_" ~ …) }}`, so Ansible looks the password up per host. All Pis still run in one `ansible-playbook` call (reboots one at a time), and no password is written to disk or shown in `ps`. Taken-out Pis are excluded with `--limit '<limit>:!host'`.
6. Runs `ansible-playbook update.yml -e genstart=<value>` in `Update - RPI`.
7. Runs `ansible-playbook verify.yml`, unless `update.yml` itself stopped (exit 1, 5, 99 or 250), or `--uden-verify`, `--check`, `--syntax-check` or a `--list-*` option was given.
8. Prints the result of each playbook, any Pis that were taken out, the total duration and the log path.

## Usage

```shell
./Update_Ansible_RPI.sh                  # update all, reboot where needed, then verify
./Update_Ansible_RPI.sh -n               # update without reboot
./Update_Ansible_RPI.sh --limit pi1      # only one Pi
./Update_Ansible_RPI.sh --kun-verify     # only check status, update nothing
./Update_Ansible_RPI.sh --tags apt       # other options go to update.yml
```

| Option | Meaning |
| --- | --- |
| `-n`, `--ingen-genstart` | No reboot (`genstart=nej`). |
| `--genstart-alle` | Reboot all Pis (`genstart=alle`). |
| `-e genstart=nej\|behov\|alle` | Same as the two options above. Other `-e` values go to `update.yml`. |
| `--kun-verify` | Skip the update, run only `verify.yml`. |
| `--uden-verify` | Skip `verify.yml`. |
| `--samme-password` | Try the first working sudo password on the following Pis before asking. |
| `-l`, `--limit` | Limit to some hosts. Also used for `verify.yml` and the host count. |
| `-v` … `-vvvv` | Passed to both playbooks. |
| `-K`, `--become-password-file` | Refused: the script asks for sudo passwords itself. |
| `-h`, `--help` | Print the help text from the script's header. |

Default is `genstart=behov`: reboot only the Pis that need it.

Requires `ansible`, `ansible-playbook` and `flock`, an SSH key that logs in to the Pis, and a filled-in `Update - RPI/inventory.ini` (copy it from `inventory.ini.example`).

## Notes

- Exit code: 0 if everything went well. Otherwise the exit code of `update.yml` if it failed, else that of `verify.yml`, else `4` if a Pi was taken out. `2` means one or more Pis failed, `4` means one or more could not be reached or had a wrong sudo password.
- A password prompt needs a terminal. Without one, the script still runs as long as every Pi has NOPASSWD sudo.
- Unlike [update-all.sh](update-all.md), this script reboots by default (`genstart=behov`) and runs `verify.yml` afterwards.
- `--kun-verify` and `--uden-verify` together is refused, since nothing would run.
- The script finds `Update - RPI` next to itself (through symlinks), so it can be started from any folder, but it must stay in `Bash/Ansible`.
- Colours are only used when output goes to a terminal. The log file has no colour codes.
- Output and the built-in help are in Danish.
