#!/usr/bin/env python3
"""Byg ansible-total-update.pdf ud fra guide.md.

Brug:  python3 docs/build_pdf.py [guide.md] [output.pdf]
       (uden argumenter: guide.md -> ansible-total-update.pdf i samme mappe som scriptet)
Kræver: python3-reportlab og fonts-dejavu-core

Understøttet markdown-delmængde:
  frontmatter (title, subtitle, version, dato), ## / ### overskrifter,
  afsnit, "- " punkter, "- [ ]" / "- [x]" tjekpunkter, ```lang [filnavn] kodeblokke,
  tabeller med | ... |, "> [!WARNING]" / "> [!NOTE]" bokse,
  inline **fed**, *kursiv* og `kode`.
Statusceller ("Ikke startet", "I gang", "Færdig", "Blokeret") farves automatisk.
"""
import re
import sys
from datetime import date
from pathlib import Path
from xml.sax.saxutils import escape

from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.lib.units import mm
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.pdfgen import canvas as rl_canvas
from reportlab.platypus import (KeepTogether, Paragraph, SimpleDocTemplate, Spacer, Table,
                                TableStyle, XPreformatted)
from reportlab.platypus.flowables import HRFlowable

# ---------------------------------------------------------------- fonte
FONT_DIR = Path("/usr/share/fonts/truetype/dejavu")   # Debian: fonts-dejavu-core


def _font(name, filename, fallback):
    """Registrér font; brug fallback-filen hvis den ønskede mangler (fx uden fonts-dejavu-extra)."""
    path = FONT_DIR / filename
    if not path.exists():
        path = FONT_DIR / fallback
    pdfmetrics.registerFont(TTFont(name, str(path)))


_font("Sans", "DejaVuSans.ttf", "DejaVuSans.ttf")
_font("Sans-Bold", "DejaVuSans-Bold.ttf", "DejaVuSans.ttf")
_font("Sans-Italic", "DejaVuSans-Oblique.ttf", "DejaVuSans.ttf")
_font("Sans-BoldItalic", "DejaVuSans-BoldOblique.ttf", "DejaVuSans-Bold.ttf")
_font("Mono", "DejaVuSansMono.ttf", "DejaVuSansMono.ttf")
_font("Mono-Bold", "DejaVuSansMono-Bold.ttf", "DejaVuSansMono.ttf")
pdfmetrics.registerFontFamily("Sans", normal="Sans", bold="Sans-Bold",
                              italic="Sans-Italic", boldItalic="Sans-BoldItalic")
pdfmetrics.registerFontFamily("Mono", normal="Mono", bold="Mono-Bold",
                              italic="Mono", boldItalic="Mono-Bold")

# ---------------------------------------------------------------- farver
INK = colors.HexColor("#1F2933")
MUTED = colors.HexColor("#6B7280")
ACCENT = colors.HexColor("#1D5C63")
ACCENT_LIGHT = colors.HexColor("#E6F0F1")
RULE = colors.HexColor("#D1D5DB")
CODE_BG = colors.HexColor("#F3F4F6")
CODE_COMMENT = "#6B7280"
INLINE_CODE = "#9A3412"

STATUS_COLORS = {
    "ikke startet": ("#F3F4F6", "#4B5563"),
    "i gang": ("#FEF3C7", "#92400E"),
    "færdig": ("#D1FAE5", "#065F46"),
    "blokeret": ("#FEE2E2", "#991B1B"),
}
CALLOUTS = {
    "WARNING": ("Advarsel", "#FEF3C7", "#D97706"),
    "NOTE": ("Note", "#E6F0F1", "#1D5C63"),
}

MONTHS = ["januar", "februar", "marts", "april", "maj", "juni", "juli",
          "august", "september", "oktober", "november", "december"]

# ---------------------------------------------------------------- styles
PAGE_W, PAGE_H = A4
MARGIN_L = MARGIN_R = 20 * mm
MARGIN_T = 20 * mm
MARGIN_B = 20 * mm
FRAME_PAD = 6  # SimpleDocTemplate-frames har 6 pt indvendig margin
AVAIL_W = PAGE_W - MARGIN_L - MARGIN_R - 2 * FRAME_PAD

S = {
    "title": ParagraphStyle("title", fontName="Sans-Bold", fontSize=21, leading=26,
                            textColor=INK, spaceAfter=4),
    "subtitle": ParagraphStyle("subtitle", fontName="Sans", fontSize=11.5, leading=15,
                               textColor=MUTED, spaceAfter=6),
    "meta": ParagraphStyle("meta", fontName="Sans", fontSize=8.5, leading=11,
                           textColor=MUTED),
    "h2": ParagraphStyle("h2", fontName="Sans-Bold", fontSize=14, leading=18,
                         textColor=ACCENT, spaceBefore=16, spaceAfter=7, keepWithNext=1),
    "h3": ParagraphStyle("h3", fontName="Sans-Bold", fontSize=11, leading=14,
                         textColor=INK, spaceBefore=10, spaceAfter=5, keepWithNext=1),
    "body": ParagraphStyle("body", fontName="Sans", fontSize=9.5, leading=13.5,
                           textColor=INK, spaceAfter=7, alignment=TA_LEFT),
    "bullet": ParagraphStyle("bullet", fontName="Sans", fontSize=9.5, leading=13.5,
                             textColor=INK, leftIndent=14, bulletIndent=3,
                             bulletFontName="Sans", bulletFontSize=9.5, spaceAfter=4),
    "check": ParagraphStyle("check", fontName="Sans", fontSize=9.5, leading=13.5,
                            textColor=INK, leftIndent=16, bulletIndent=2,
                            bulletFontName="Sans", bulletFontSize=11, spaceAfter=4),
    "cell": ParagraphStyle("cell", fontName="Sans", fontSize=8.5, leading=11,
                           textColor=INK),
    "cell_head": ParagraphStyle("cell_head", fontName="Sans-Bold", fontSize=8.5,
                                leading=11, textColor=ACCENT),
    "code": ParagraphStyle("code", fontName="Mono", fontSize=8.2, leading=11,
                           textColor=INK, backColor=CODE_BG, borderColor=RULE,
                           borderWidth=0.5, borderPadding=(6, 7, 6, 7),
                           leftIndent=7, rightIndent=7, spaceBefore=8, spaceAfter=12),
    "code_caption": ParagraphStyle("code_caption", fontName="Mono-Bold", fontSize=7.8,
                                   leading=10, textColor=MUTED, spaceBefore=4,
                                   spaceAfter=0, keepWithNext=1),
    "callout": ParagraphStyle("callout", fontName="Sans", fontSize=9.2, leading=13,
                              textColor=INK),
}


# ---------------------------------------------------------------- inline markdown
def inline(text: str) -> str:
    """Markdown-inline → reportlab-markup (escaper først)."""
    codes = []

    def stash(m):
        codes.append(m.group(1))
        return f"\x00{len(codes) - 1}\x00"

    text = re.sub(r"`([^`]+)`", stash, text)
    text = escape(text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", text)
    text = re.sub(r"(?<![\w*])\*(?!\s)(.+?)(?<!\s)\*(?![\w*])", r"<i>\1</i>", text)

    def unstash(m):
        code = escape(codes[int(m.group(1))])
        return f'<font name="Mono" color="{INLINE_CODE}">{code}</font>'

    text = re.sub(r"\x00(\d+)\x00", unstash, text)
    # kode inde i fed tekst skal også være fed
    text = re.sub(r"<b>(.*?)</b>",
                  lambda m: "<b>" + m.group(1).replace('name="Mono"', 'name="Mono-Bold"') + "</b>",
                  text)
    return text


def plain(text: str) -> str:
    return re.sub(r"[`*]", "", text)


# ---------------------------------------------------------------- kode
def code_markup(code: str, lang: str) -> str:
    out = []
    for line in code.split("\n"):
        m = None
        if lang in ("bash", "sh", "yaml", "yml", "ini", "cfg", "text", ""):
            m = re.search(r"(^|\s)(#.*)$", line) if lang != "text" else None
        if m:
            head, comment = line[:m.start(2)], m.group(2)
            out.append(escape(head) + f'<font color="{CODE_COMMENT}">{escape(comment)}</font>')
        else:
            out.append(escape(line))
    return "\n".join(out)


# ---------------------------------------------------------------- tabeller
def measure(cell: str, font: str, size: float = 8.5):
    """(samlet bredde, bredeste ord) – `kode` måles med Mono, resten med font."""
    total, longest = 0.0, 0.0
    if cell.strip().lower() in STATUS_COLORS:          # statusceller må ikke ombrydes
        w = pdfmetrics.stringWidth(cell.strip(), "Sans-Bold", size)
        return w, w
    for idx, seg in enumerate(cell.replace("*", "").split("`")):
        f = "Mono" if idx % 2 else font
        total += pdfmetrics.stringWidth(seg, f, size)
        for w in seg.split():
            longest = max(longest, pdfmetrics.stringWidth(w, f, size))
    return total, longest


def column_widths(rows, avail):
    pad = 12
    ncols = len(rows[0])
    natural, minimum = [0.0] * ncols, [0.0] * ncols
    for r_i, row in enumerate(rows):
        font = "Sans-Bold" if r_i == 0 else "Sans"
        for c, cell in enumerate(row):
            total, longest = measure(cell.strip(), font)
            natural[c] = max(natural[c], total + pad)
            minimum[c] = max(minimum[c], longest + pad)
    if sum(natural) <= avail:
        extra = avail - sum(natural)
        tot = sum(natural)
        return [n + extra * n / tot for n in natural]
    remaining = avail - sum(minimum)
    flex = [n - m for n, m in zip(natural, minimum)]
    tot = sum(flex) or 1
    return [m + max(remaining, 0) * f / tot for m, f in zip(minimum, flex)]


def build_table(rows):
    widths = column_widths(rows, AVAIL_W)
    data, style_cmds = [], [
        ("BACKGROUND", (0, 0), (-1, 0), ACCENT_LIGHT),
        ("LINEBELOW", (0, 0), (-1, 0), 0.8, ACCENT),
        ("LINEBELOW", (0, 1), (-1, -1), 0.4, RULE),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("LEFTPADDING", (0, 0), (-1, -1), 5),
        ("RIGHTPADDING", (0, 0), (-1, -1), 5),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]
    for r_i, row in enumerate(rows):
        out_row = []
        for c_i, cell in enumerate(row):
            key = plain(cell).strip().lower()
            if r_i > 0 and key in STATUS_COLORS:
                bg, fg = STATUS_COLORS[key]
                style_cmds.append(("BACKGROUND", (c_i, r_i), (c_i, r_i), colors.HexColor(bg)))
                out_row.append(Paragraph(f'<font color="{fg}"><b>{escape(cell.strip())}</b></font>',
                                         S["cell"]))
            else:
                out_row.append(Paragraph(inline(cell.strip()),
                                         S["cell_head"] if r_i == 0 else S["cell"]))
        data.append(out_row)
    t = Table(data, colWidths=widths, repeatRows=1, hAlign="LEFT")
    t.setStyle(TableStyle(style_cmds))
    return [t, Spacer(1, 10)]


def build_callout(kind, lines):
    label, bg, border = CALLOUTS.get(kind, CALLOUTS["NOTE"])
    text = f'<b><font color="{border}">{label}:</font></b> ' + inline(" ".join(lines))
    t = Table([[Paragraph(text, S["callout"])]], colWidths=[AVAIL_W], hAlign="LEFT")
    t.setStyle(TableStyle([
        ("BACKGROUND", (0, 0), (-1, -1), colors.HexColor(bg)),
        ("LINEBEFORE", (0, 0), (0, -1), 3, colors.HexColor(border)),
        ("LEFTPADDING", (0, 0), (-1, -1), 10),
        ("RIGHTPADDING", (0, 0), (-1, -1), 10),
        ("TOPPADDING", (0, 0), (-1, -1), 7),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 7),
    ]))
    return [Spacer(1, 2), t, Spacer(1, 10)]


# ---------------------------------------------------------------- parser
def parse(md: str):
    meta = {}
    lines = md.split("\n")
    if lines and lines[0].strip() == "---":
        end = lines.index("---", 1)
        for ln in lines[1:end]:
            if ":" in ln:
                k, v = ln.split(":", 1)
                meta[k.strip()] = v.strip()
        lines = lines[end + 1:]

    story, para = [], []

    def flush_para():
        if para:
            story.append(Paragraph(inline(" ".join(para)), S["body"]))
            para.clear()

    i = 0
    while i < len(lines):
        line = lines[i]
        stripped = line.strip()

        if stripped.startswith("```"):
            flush_para()
            parts = stripped[3:].split(None, 1)
            lang = parts[0] if parts else ""
            caption = parts[1] if len(parts) > 1 else ""
            body = []
            i += 1
            while i < len(lines) and not lines[i].strip().startswith("```"):
                body.append(lines[i])
                i += 1
            i += 1
            block = []
            if caption:
                block.append(Paragraph(escape(caption), S["code_caption"]))
            longest = max((len(ln) for ln in body), default=0)
            style = S["code"]
            if longest > 88:  # krymp skriften, så lange linjer ikke løber ud af boksen
                size = max(6.4, style.fontSize * 88 / longest)
                style = ParagraphStyle("code_small", parent=style, fontSize=size, leading=size * 1.34)
            block.append(XPreformatted(code_markup("\n".join(body), lang), style))
            story.extend(block if len(body) > 12 else [KeepTogether(block)])
            continue

        if stripped.startswith("|"):
            flush_para()
            rows = []
            while i < len(lines) and lines[i].strip().startswith("|"):
                cells = [c for c in lines[i].strip().strip("|").split("|")]
                if not all(re.fullmatch(r"\s*:?-{2,}:?\s*", c) for c in cells):
                    rows.append(cells)
                i += 1
            story.extend(build_table(rows))
            continue

        if stripped.startswith(">"):
            flush_para()
            kind, body = "NOTE", []
            while i < len(lines) and lines[i].strip().startswith(">"):
                content = lines[i].strip()[1:].strip()
                m = re.fullmatch(r"\[!(\w+)\]", content)
                if m:
                    kind = m.group(1).upper()
                elif content:
                    body.append(content)
                i += 1
            story.extend(build_callout(kind, body))
            continue

        if stripped.startswith("## "):
            flush_para()
            story.append(Paragraph(inline(stripped[3:]), S["h2"]))
        elif stripped.startswith("### "):
            flush_para()
            story.append(Paragraph(inline(stripped[4:]), S["h3"]))
        elif re.match(r"- \[( |x|X)\] ", stripped):
            flush_para()
            done = stripped[3] in "xX"
            story.append(Paragraph(inline(stripped[6:]), S["check"],
                                   bulletText="☑" if done else "☐"))
        elif stripped.startswith("- "):
            flush_para()
            story.append(Paragraph(inline(stripped[2:]), S["bullet"], bulletText="•"))
        elif not stripped:
            flush_para()
        else:
            para.append(stripped)
        i += 1
    flush_para()
    return meta, keep_headings_with_content(keep_checklists_together(story))


def keep_checklists_together(story):
    """Tjeklister deles ikke over to sider."""
    out, run = [], []
    for f in story + [None]:
        if isinstance(f, Paragraph) and f.style.name == "check":
            run.append(f)
            continue
        if run:
            out.append(KeepTogether(run) if len(run) > 1 else run[0])
            run = []
        if f is not None:
            out.append(f)
    return out


def keep_headings_with_content(story):
    """Hold hver overskrift sammen med det første indhold under den (ingen forældreløse overskrifter)."""
    out, i = [], 0
    glue = ("h2", "h3", "code_caption")
    while i < len(story):
        f = story[i]
        if isinstance(f, Paragraph) and f.style.name in ("h2", "h3"):
            group, j = [f], i + 1
            while j < len(story):
                nxt = story[j]
                j += 1
                if isinstance(nxt, KeepTogether):
                    group.extend(nxt._content)
                    break
                group.append(nxt)
                if not (isinstance(nxt, Paragraph) and nxt.style.name in glue):
                    break
            out.append(KeepTogether(group))
            i = j
        else:
            out.append(f)
            i += 1
    return out


# ---------------------------------------------------------------- side-layout
class NumberedCanvas(rl_canvas.Canvas):
    footer_left = ""

    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self._saved = []

    def showPage(self):
        self._saved.append(dict(self.__dict__))
        self._startPage()

    def save(self):
        total = len(self._saved)
        for state in self._saved:
            self.__dict__.update(state)
            self._draw_footer(total)
            super().showPage()
        super().save()

    def _draw_footer(self, total):
        self.saveState()
        self.setStrokeColor(RULE)
        self.setLineWidth(0.5)
        x0, x1 = MARGIN_L + FRAME_PAD, PAGE_W - MARGIN_R - FRAME_PAD
        self.line(x0, 13 * mm, x1, 13 * mm)
        self.setFont("Sans", 7.5)
        self.setFillColor(MUTED)
        self.drawString(x0, 9 * mm, self.footer_left)
        self.drawRightString(x1, 9 * mm,
                             f"Side {self._pageNumber} af {total}")
        self.restoreState()


def danish_date(iso: str) -> str:
    try:
        d = date.fromisoformat(iso)
        return f"{d.day}. {MONTHS[d.month - 1]} {d.year}"
    except ValueError:
        return iso


def main():
    here = Path(__file__).resolve().parent
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else here / "guide.md"
    out = Path(sys.argv[2]) if len(sys.argv) > 2 else here / "ansible-total-update.pdf"
    meta, body = parse(src.read_text(encoding="utf-8"))

    title = meta.get("title", "Guide")
    version = meta.get("version", "")
    updated = danish_date(meta.get("dato", ""))

    head = [
        Paragraph(inline(title), S["title"]),
        Paragraph(inline(meta.get("subtitle", "")), S["subtitle"]),
        Paragraph(f"Version {escape(version)} &nbsp;·&nbsp; Opdateret {escape(updated)}"
                  f" &nbsp;·&nbsp; Levende dokument – opdateres løbende", S["meta"]),
        Spacer(1, 8),
        HRFlowable(width="100%", thickness=1.2, color=ACCENT, spaceAfter=2),
    ]

    NumberedCanvas.footer_left = f"{plain(title)} · v{version} · {updated}"
    doc = SimpleDocTemplate(str(out), pagesize=A4,
                            leftMargin=MARGIN_L, rightMargin=MARGIN_R,
                            topMargin=MARGIN_T, bottomMargin=MARGIN_B,
                            title=plain(title), subject=meta.get("subtitle", ""),
                            creator="build_pdf.py")
    doc.build(head + body, canvasmaker=NumberedCanvas)
    print(f"Skrev {out}")


if __name__ == "__main__":
    main()
