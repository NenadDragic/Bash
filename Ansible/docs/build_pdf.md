# Build the Guide PDF - build_pdf.py

This script converts `guide.md` into `ansible-total-update.pdf` with ReportLab, using its own small Markdown parser and page layout.

## How it works

1. Reads the Markdown source (default `guide.md` next to the script) and splits it into frontmatter (`title`, `subtitle`, `version`, `dato`) and body.
2. Parses the supported Markdown subset into ReportLab flowables:
   - `##` / `###` headings, paragraphs, `- ` bullets and `- [ ]` / `- [x]` checklist items,
   - fenced code blocks (```` ```lang [filename] ````), with `#` comments greyed out in shell, YAML and ini blocks,
   - `| ... |` tables, with column widths measured from the content,
   - `> [!WARNING]` / `> [!NOTE]` callout boxes,
   - inline `**bold**`, `*italic*` and `` `code` ``.
3. Colours status cells in tables automatically (`Ikke startet`, `I gang`, `Færdig`, `Blokeret`).
4. Keeps checklists together and headings together with the content that follows them, so they are not split across pages.
5. Builds an A4 document with a title block (title, subtitle, version, Danish-formatted date), 20 mm margins and a footer with the title, version, date and "Side x af y", and writes the PDF.

## Usage

```shell
python3 docs/build_pdf.py                       # guide.md -> ansible-total-update.pdf in docs/
python3 docs/build_pdf.py input.md output.pdf   # other source / target
```

Prerequisites:

- `python3-reportlab`
- `fonts-dejavu-core` (fonts are read from `/usr/share/fonts/truetype/dejavu`; if a bold or italic variant is missing, the regular DejaVu face is used instead, but the regular DejaVu Sans and DejaVu Sans Mono files must be present)

## Notes

- Only the Markdown subset listed above is supported; other syntax is rendered as plain text.
- `guide.md` and the PDF are listed in `.gitignore` and exist only locally (see the guide's own section on what is kept out of git).
- Prints `Skrev <file>` when done.
