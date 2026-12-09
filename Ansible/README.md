# Ansible – Total Update

Opdaterer Raspberry Pi'er, Ubuntu Server, Ubuntu Desktop og Debian-laptoppen
fra laptoppen, i stil med `Total_Update_RaspberryPi.sh` / `Total_Update_Debian.sh`.

Den fulde guide (`docs/guide.md` → `docs/ansible-total-update.pdf`, bygges med `docs/build_pdf.py`)
holdes lokalt og er i `.gitignore`, fordi den indeholder IP-adresser og brugernavne.

## Struktur

```
Ansible/
├── update-all.sh              # kør alle mapper i rækkefølge (Ubuntu via Update_Ansible_Ubuntu.sh)
├── Update_Ansible_RPI.sh      # kun Raspberry Pi'er: sudo-tjek/password pr. Pi, opdatér, genstart ved behov, verify
├── Update_Ansible_Ubuntu.sh   # Ubuntu Server + Desktop: sudo-password pr. maskine, opdatér, verify
├── common/
│   ├── total_update.yml       # selve opdateringen (fælles logik)
│   └── verify.yml             # tjek om alt er opdateret
├── Update - RPI/              # Raspberry Pi'er
├── Update - Ubuntu Server/    # Ubuntu-servere (sudo med password)
├── Update - Ubuntu Desktop/   # Ubuntu-desktops og -laptops (sudo med password)
├── Update - Debian Laptop/    # denne laptop (lokalt, spørger om sudo-password)
└── docs/
```

Hver `Update - …`-mappe har sin egen `ansible.cfg`, `inventory.ini`, `update.yml` og `verify.yml`.
`inventory.ini` er i `.gitignore` – i git ligger kun skabelonen `inventory.ini.example`.
Kør altid fra mappen, fordi Ansible kun læser `ansible.cfg` i den mappe, du står i.

## Første gang efter clone

```bash
cd ~/git/Bash/Ansible
for d in Update\ -\ */; do cp -n "$d/inventory.ini.example" "$d/inventory.ini"; done
# udfyld inventory.ini i de mapper, der skal bruges (aliasser fra ~/.ssh/config)
```

## Hurtigt

```bash
cd ~/git/Bash/Ansible
./update-all.sh -e genstart=behov          # alt, genstart hvor nødvendigt

cd ~/git/Bash/Ansible/"Update - RPI"
ansible-playbook update.yml -e genstart=behov
ansible-playbook verify.yml                # er alt opdateret?
```

## Ubuntu 25.10 og nyere: sudo-rs

Ubuntu bruger fra 25.10 `sudo-rs` som `sudo`. Den pakker Ansibles password-prompt ind
i sin egen (`[sudo: <prompt>] Password:`), så ansible-core 2.14 ikke genkender den og
venter til timeout. Den klassiske sudo findes stadig som `/usr/bin/sudo.ws`, så
Ubuntu-inventories sætter `ansible_become_exe=/usr/bin/sudo.ws` (se `inventory.ini.example`).

Ubuntu-maskinerne har sudo med password, og hver har sin egen bruger.
`Update_Ansible_Ubuntu.sh` spørger derfor om password pr. maskine i starten og kører
derefter uden at spørge mere. Se [Update_Ansible_Ubuntu.md](Update_Ansible_Ubuntu.md).
`update-all.sh` kører Ubuntu-mapperne via wrapperen, så den spørger om passwords, når den når dertil.

Raspberry Pi'erne køres på samme måde via `Update_Ansible_RPI.sh`: den tjekker
først `sudo -n` på hver Pi og spørger kun om password, hvor sudo ikke er sat op
uden (NOPASSWD). Så virker den både før og efter, at `010_pi-nopasswd` er fjernet.
Se [Update_Ansible_RPI.md](Update_Ansible_RPI.md).

