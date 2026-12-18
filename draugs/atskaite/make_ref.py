"""Pandoc reference.docx: Times New Roman 12, melni virsraksti, A4, 2,5/2/2/3 cm malas."""
import subprocess, sys
from docx import Document
from docx.shared import Pt, Cm, RGBColor
from docx.oxml.ns import qn
out = sys.argv[1]
subprocess.run(f"pandoc -o {out} --print-default-data-file reference.docx", shell=True, check=True)
d = Document(out)
def font(st, name, size, bold=None, italic=None):
    st.font.name = name; st.font.size = Pt(size); st.font.color.rgb = RGBColor(0, 0, 0)
    rpr = st.element.get_or_add_rPr(); rf = rpr.find(qn('w:rFonts'))
    if rf is None: rf = rpr.makeelement(qn('w:rFonts'), {}); rpr.append(rf)
    for a in ('w:ascii', 'w:hAnsi', 'w:cs', 'w:eastAsia'): rf.set(qn(a), name)
    for a in ('w:asciiTheme', 'w:hAnsiTheme', 'w:cstheme', 'w:eastAsiaTheme'):
        if rf.get(qn(a)) is not None: del rf.attrib[qn(a)]
    if bold is not None: st.font.bold = bold
    if italic is not None: st.font.italic = italic
S0 = d.styles
class _S(dict):
    pass
S = _S({st.name: st for st in S0})
for n in ('Normal', 'Body Text', 'First Paragraph', 'Compact'):
    if n in S:
        font(S[n], 'Times New Roman', 12)
        S[n].paragraph_format.space_after = Pt(4); S[n].paragraph_format.line_spacing = 1.15
for n, sz in (('Heading 1', 15), ('Heading 2', 13), ('Title', 20)):
    font(S[n], 'Times New Roman', sz, bold=True, italic=False)
    S[n].paragraph_format.space_before = Pt(14 if n == 'Heading 1' else 10); S[n].paragraph_format.space_after = Pt(6)
for n in ('Source Code', 'Verbatim Char'):
    if n in S: font(S[n], 'Consolas', 8.5)
sec = d.sections[0]
sec.page_width, sec.page_height = Cm(21), Cm(29.7)
sec.left_margin, sec.right_margin, sec.top_margin, sec.bottom_margin = Cm(3), Cm(2), Cm(2), Cm(2)
d.core_properties.author = "Dēvids Geks"
d.save(out)
