# Bash

This repository contains a collection of projects, tools and files that I use on a daily basis, and that I continuously optimize as I gain new knowledge and experience.

## Overview

The projects and files included in this repository are meant to be tools and resources that make my daily tasks easier and more efficient. Some of these projects might be scripts that automate repetitive tasks, while others might be templates or libraries that I use to jumpstart new projects.

## Scripts

| Script | Documentation | Description |
| --- | --- | --- |
| `Ansible/update-all.sh` | [update-all.md](Ansible/update-all.md) | Runs the Ansible "Total Update" playbook for every machine-type folder in turn and prints a combined result. See also [Ansible/README.md](Ansible/README.md). |
| `Ansible/docs/build_pdf.py` | [build_pdf.md](Ansible/docs/build_pdf.md) | Builds `ansible-total-update.pdf` from `guide.md` with ReportLab. |
| `Backup_Clean_Play/Dedupe_Against_Primary.sh` | [Dedupe_Against_Primary.md](Backup_Clean_Play/Dedupe_Against_Primary.md) | Finds (and with `--apply` removes) files in secondary folders that already exist in a primary folder. |
| `Backup_Clean_Play/TotalCleanUpScriptAnalyze.sh` | [TotalCleanUpScriptAnalyze.md](Backup_Clean_Play/TotalCleanUpScriptAnalyze.md) | Reports disk usage and runs the dedupe script in report mode for every backup folder. |
| `Backup_Clean_Play/TotalCleanUpScriptCleanUp.sh` | [TotalCleanUpScriptCleanUp.md](Backup_Clean_Play/TotalCleanUpScriptCleanUp.md) | Runs the dedupe script in apply mode for every backup folder and reports disk usage afterwards. |
| `Trendy/Trendy.py` | [Trendy.md](Trendy/Trendy.md) | Writes every `Type` × `Stream` combination from `trendyscreen-channels.xlsx` to `trendy.xlsx`. |
| `Trendy/Trendy_Count.py` | [Trendy_Count.md](Trendy/Trendy_Count.md) | Prints the same combinations as a numbered list. |
| `Trendy/Trendy_Only_A.py` | [Trendy_Only_A.md](Trendy/Trendy_Only_A.md) | Writes the unique `Type` values to `trendy_column_A.xlsx`. |
| `Trendy/Sort.py` | [Sort.md](Trendy/Sort.md) | Like `Trendy.py`, but only for the types `Live Streams` and `Movies`; writes `Trendy_Keep.xlsx`. |

The Loppe and Power scraper scripts moved to the [Devices](https://github.com/NenadDragic/Devices) repo (`RaspberryPi/Admin/Loppe` and `RaspberryPi/Admin/Power`), where they run from on the `admin` Pi.

## Development

I am constantly working on optimizing and improving the projects and files included in this repository. Whenever I gain new knowledge or experience, I try to apply it to these projects to make them more efficient and effective.

However, I also recognize that there is always room for improvement, and I welcome suggestions and feedback from the community. If you have any ideas on how I can optimize my work, feel free to reach out to me by:

- Creating an issue in this repository
- Sending me an email at [nenad@dragic.com]

I appreciate any and all feedback, and I will do my best to incorporate your suggestions into my work!
