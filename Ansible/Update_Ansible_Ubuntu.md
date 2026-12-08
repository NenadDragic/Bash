# Update All Ubuntu Machines - Update_Ansible_Ubuntu.sh

This script updates every Ubuntu machine in `Update - Ubuntu Server/inventory.ini` and `Update - Ubuntu Desktop/inventory.ini` with Ansible, runs `verify.yml` for each machine, and prints a combined result. It works like [Update_Ansible_RPI.sh](Update_Ansible_RPI.md), but the Ubuntu machines need a sudo password. See [README.md](README.md) for the whole Ansible setup.

## How it works

1. Reads its options (see the table below). Anything it does not recognise is passed on unchanged to `ansible-playbook update.yml`.
2. Stops with an error if:
   - it is run as root, or not in a terminal (it must ask for passwords),
   - `ansible`, `ansible-playbook` or `flock` is missing,
   - a folder, its `ansible.cfg`, `update.yml` or `verify.yml` is missing,
   - no hosts match (also after `--limit`).
3. Takes a lock with `flock` on `~/.local/state/ansible-update/ubuntu.lock` and writes the Ansible log to `~/.local/state/ansible-update/ubuntu-YYYYMMDD-HHMMSS.log`. Logs older than 90 days are deleted.
4. **Passwords first.** For each machine it checks that it answers (`ping`), asks for its sudo password and checks it with a harmless `sudo true`. Three wrong tries skip that machine. With `--samme-password` a password that works is tried on the next machines before asking again.
5. Then it runs unattended: for each machine `update.yml --limit <host>` and then `verify.yml --limit <host>`.
6. Prints one line per machine, the total duration and the log path.

## Passwords

Passwords are kept only in the script's memory. Ansible gets each one from a small helper script in a private temporary folder (mode 700, deleted on exit) that prints the environment variable `UBU_BECOME_PW`. So the password is never written to disk, never in the log and never visible in `ps`. A pipe (`<(...)`) does not work, because Ansible resolves the path of `--become-password-file` and cannot find it.

## sudo-rs

Ubuntu 25.10 and newer use `sudo-rs` as `sudo`. It wraps Ansible's password prompt in its own prompt, so ansible-core 2.14 does not recognise it and times out. The inventories therefore set `ansible_become_exe=/usr/bin/sudo.ws` (the classic sudo, still installed).

## Usage

```shell
./Update_Ansible_Ubuntu.sh                    # update all, verify
./Update_Ansible_Ubuntu.sh --limit host1      # only one machine
./Update_Ansible_Ubuntu.sh --kun-server       # only Ubuntu Server
./Update_Ansible_Ubuntu.sh --kun-verify       # only check status
./Update_Ansible_Ubuntu.sh --samme-password   # ask once if the passwords are the same
```

| Option | Meaning |
| --- | --- |
| `-n`, `--ingen-genstart` | No reboot anywhere. |
| `--genstart-alle` | Reboot all machines, one at a time. |
| `-e genstart=nej\|behov\|alle` | Same as the two options above. Other `-e` values go to `update.yml`. |
| `--desktop-aldrig-genstart` | Desktops always get `genstart=nej`, even when a reboot option is given. `update-all.sh` always passes it. |
| `--kun-server` / `--kun-desktop` | Only one of the two folders. |
| `--kun-verify` | Skip the update, run only `verify.yml`. |
| `--uden-verify` | Skip `verify.yml`. |
| `--samme-password` | Reuse a working password for the next machines. |
| `-l`, `--limit` | Limit to some hosts. |
| `-v` … `-vvvv` | Passed to both playbooks. |
| `-h`, `--help` | Print the help text from the script's header. |

Default reboot: servers `genstart=behov` (reboot when needed), desktops `genstart=nej` (someone may be using them; reboot yourself when the summary says so). A reboot option on the command line applies to both, unless `--desktop-aldrig-genstart` is given.

## Exit codes

| Code | Meaning |
| --- | --- |
| 0 | Everything went well. |
| 1 | The script stopped (missing tool, folder or hosts). |
| 2 | One or more machines failed. |
| 4 | One or more machines could not be reached or got a wrong password three times. |
| 99 | Stopped with Ctrl+C. |
