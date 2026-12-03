# Ansible – Total Update

Opdaterer Raspberry Pi'er, Ubuntu Server, Ubuntu Desktop og Debian-laptoppen
fra laptoppen, i stil med `Total_Update_RaspberryPi.sh` / `Total_Update_Debian.sh`.

Den fulde guide (`docs/guide.md` → `docs/ansible-total-update.pdf`, bygges med `docs/build_pdf.py`)
holdes lokalt og er i `.gitignore`, fordi den indeholder IP-adresser og brugernavne.

## Struktur

```
Ansible/
├── update-all.sh              # kør alle mapper i rækkefølge
├── Update_Ansible_RPI.sh      # kun Raspberry Pi'er: opdatér, genstart ved behov, verify
├── common/
│   ├── total_update.yml       # selve opdateringen (fælles logik)
│   └── verify.yml             # tjek om alt er opdateret
├── Update - RPI/              # Raspberry Pi'er
├── Update - Ubuntu Server/    # tom – ikke taget i brug endnu
├── Update - Ubuntu Desktop/   # tom – ikke taget i brug endnu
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
