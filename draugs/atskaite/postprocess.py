"""Pandoc DOCX pēcapstrāde: titullapa, saturs, attēlu un tabulu noformējums, lappušu numuri."""
import sys
from docx import Document
from docx.enum.text import WD_ALIGN_PARAGRAPH, WD_BREAK, WD_TAB_ALIGNMENT, WD_TAB_LEADER
from docx.oxml import OxmlElement
from docx.oxml.ns import qn
from docx.shared import Pt, Cm, Emu, RGBColor

path = sys.argv[1]
d = Document(path)
sec = d.sections[0]
maxw = sec.page_width - sec.left_margin - sec.right_margin
maxh = Cm(17)


def set_runs(par, size=None, bold=None, italic=None, font=None):
    for r in par.runs:
        if size: r.font.size = Pt(size)
        if bold is not None: r.font.bold = bold
        if italic is not None: r.font.italic = italic
        if font:
            r.font.name = font
            rpr = r._r.get_or_add_rPr(); rf = rpr.find(qn('w:rFonts'))
            if rf is None: rf = OxmlElement('w:rFonts'); rpr.append(rf)
            for a in ('w:ascii', 'w:hAnsi', 'w:cs'): rf.set(qn(a), font)
        r.font.color.rgb = RGBColor(0, 0, 0)


def clear(par):
    for r in list(par.runs): r._r.getparent().remove(r._r)


def page_break_after(par):
    par.add_run().add_break(WD_BREAK.PAGE)


for par in list(d.paragraphs):
    t = par.text
    if t == "TITLE_PAGE":
        clear(par)
        lines = [("Rīgas Tehniskā universitāte", 14, False, 0), ("Datorzinātnes, informācijas tehnoloģijas un enerģētikas fakultāte", 12, False, 0),
                 ("Studiju kurss „Datu bāzu sistēmu datu modeļi”", 13, False, 90),
                 ("4. praktiskais darbs", 20, True, 90),
                 ("Nestrukturētu un daļēji strukturētu datu glabāšanas datu bāzē iespēju izpēte:", 14, False, 6),
                 ("XML un JSON salīdzinājums", 14, False, 0),
                 ("Izpildīja: Dēvids Geks, 241RDB201", 13, False, 110),
                 ("Rīga, 2026", 13, False, 150)]
        from docx.text.paragraph import Paragraph
        nxt = Paragraph(par._p.getnext(), par._parent)
        prev = None
        for txt, sz, b_, before in lines:
            np_ = nxt.insert_paragraph_before()
            r = np_.add_run(txt); r.font.size = Pt(sz); r.font.bold = b_
            np_.alignment = WD_ALIGN_PARAGRAPH.CENTER
            np_.paragraph_format.space_before = Pt(before)
            prev = np_
        par._p.getparent().remove(par._p)
        page_break_after(prev)
    elif t == "SATURS_HEADING":
        clear(par); r = par.add_run("Saturs"); r.font.size = Pt(15); r.font.bold = True
        par.paragraph_format.space_after = Pt(10)
    elif t.startswith("TOC:"):
        txt = t[4:]
        clear(par); par.add_run(txt)
        par.paragraph_format.tab_stops.add_tab_stop(maxw, WD_TAB_ALIGNMENT.RIGHT, WD_TAB_LEADER.DOTS)
        par.paragraph_format.space_after = Pt(3)
    elif t == "PAGEBREAK":
        clear(par); page_break_after(par)
        par.paragraph_format.space_after = Pt(0)
    elif t.startswith("CAPTION:"):
        txt = t[8:]
        clear(par)
        if " attēls." in txt[:12]:
            r = par.add_run(txt); r.font.italic = True; r.font.size = Pt(11)
            par.alignment = WD_ALIGN_PARAGRAPH.CENTER
            par.paragraph_format.space_after = Pt(10)
        else:
            k = txt.index("tabula.") + len("tabula.")
            r = par.add_run(txt[:k]); r.font.bold = True; r.font.size = Pt(11)
            r = par.add_run(txt[k:]); r.font.size = Pt(11)
            par.paragraph_format.keep_with_next = True
            par.paragraph_format.space_before = Pt(8)

# attēli: platums līdz lappuses platumam, augstums ierobežots, centrēti
for s in d.inline_shapes:
    w, h = s.width, s.height
    k = min(maxw / w, maxh / h, 1.0 if w <= maxw else maxw / w)
    k = min(maxw / w, maxh / h)
    s.width, s.height = int(w * k), int(h * k)
for par in d.paragraphs:
    if par._p.xpath('.//w:drawing'):
        par.alignment = WD_ALIGN_PARAGRAPH.CENTER
        par.paragraph_format.keep_with_next = True

# kods: Consolas 8,5, pelēks fons nav (melnbalts)
for par in d.paragraphs:
    if par.style.name == "Source Code":
        set_runs(par, size=8.5, font="Consolas")
        par.paragraph_format.space_after = Pt(6)

# tabulas: melnas plānas līnijas, 10 pt
for t in d.tables:
    tblPr = t._tbl.tblPr
    for e in tblPr.findall(qn('w:tblBorders')): tblPr.remove(e)
    b = OxmlElement('w:tblBorders')
    for side in ('top', 'left', 'bottom', 'right', 'insideH', 'insideV'):
        el = OxmlElement('w:' + side); el.set(qn('w:val'), 'single'); el.set(qn('w:sz'), '4'); el.set(qn('w:color'), '000000'); b.append(el)
    tblPr.append(b)
    for e in tblPr.findall(qn('w:tblW')): tblPr.remove(e)
    w = OxmlElement('w:tblW'); w.set(qn('w:w'), '5000'); w.set(qn('w:type'), 'pct'); tblPr.append(w)
    for e in tblPr.findall(qn('w:tblLayout')): tblPr.remove(e)
    ncol = len(t.columns)
    for i, row in enumerate(t.rows):
        for cell in row.cells:
            for par in cell.paragraphs:
                code = par.style.name == "Source Code"
                set_runs(par, size=7.5 if code else (9 if ncol >= 8 else 10), bold=True if i == 0 and not code else None)
                par.paragraph_format.space_after = Pt(1)

# lappušu numuri kājenē (labajā pusē), titullapā nav
sec.different_first_page_header_footer = True
fp = sec.footer.paragraphs[0]
fp.alignment = WD_ALIGN_PARAGRAPH.RIGHT
r = fp.add_run()
for tag, txt in (('begin', None), (None, ' PAGE '), ('end', None)):
    if tag:
        fc = OxmlElement('w:fldChar'); fc.set(qn('w:fldCharType'), tag); r._r.append(fc)
    else:
        it = OxmlElement('w:instrText'); it.set(qn('xml:space'), 'preserve'); it.text = txt; r._r.append(it)
r.font.size = Pt(10)

d.core_properties.author = "Dēvids Geks"
d.core_properties.title = "4. praktiskais darbs: XML un JSON salīdzinājums"
d.save(path)
