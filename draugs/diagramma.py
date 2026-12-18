#!/usr/bin/env python3
"""Drauga darba 1. attēls (darbā izveidotās tabulas) - Graphviz, melnbalts."""
import os, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
FONT = "Liberation Sans"

def esc(s):
    return str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")

def tbl(nid, title, color, cols, note=None):
    rows = ['<tr><td bgcolor="%s" colspan="2"><font color="white"><b>%s</b></font></td></tr>' % (color, esc(title))]
    for c, t in cols:
        rows.append('<tr><td align="left">%s</td><td align="left"><font color="#333333">%s</font></td></tr>' % (esc(c), esc(t)))
    if note:
        rows.append('<tr><td colspan="2" align="left" border="0"><font point-size="8.5"><i>%s</i></font></td></tr>' % esc(note))
    return '%s [label=<<table border="0" cellborder="1" cellspacing="0" cellpadding="4">%s</table>>];' % (nid, "".join(rows))

L = ['digraph G { rankdir=TB; nodesep=0.35; ranksep=0.6; compound=true;',
     'node [shape=plaintext fontname="%s" fontsize=10]; edge [fontname="%s" fontsize=9 color="#333333"];' % (FONT, FONT)]
L.append('subgraph cluster_xml { label="XML glabāšana (XMLType, BINARY XML + XSD shēma)"; fontname="%s"; style=rounded; labeljust=l; fontsize=12; color="#000000";' % FONT)
L.append(tbl("px", "PRODUKTI_XML  (of XMLType)", "#000000",
             [("OBJECT_VALUE", "XMLType: produkts.xsd#produkts")], "objektu tabula, 300 dokumentu"))
L.append(tbl("sx", "PASUTIJUMI_XML", "#000000",
             [("ID  PK", "NUMBER(6)"), ("IEVADE", "VARCHAR2(10)"), ("DOK", "XMLType: pasutijums.xsd#pasutijums")],
             "5000 dokumentu; rinda/@produkts = produkts/@kods"))
L.append("}")
L.append('subgraph cluster_json { label="JSON glabāšana (JSON tips, OSON + JSON shēma)"; fontname="%s"; style=rounded; labeljust=l; fontsize=12; color="#000000";' % FONT)
L.append(tbl("pj", "PRODUKTI_JSON", "#000000",
             [("KODS  PK", "VARCHAR2(5)"), ("DOK", "JSON VALIDATE produkta shēma")], "300 dokumentu"))
L.append(tbl("sj", "PASUTIJUMI_JSON", "#000000",
             [("ID  PK", "NUMBER(6)"), ("IEVADE", "VARCHAR2(10)"), ("DOK", "JSON VALIDATE pasūtījuma shēma")],
             "5000 dokumentu; $.rindas[*].produkts = $.kods"))
L.append("}")
L.append(tbl("df", "DOK_FAILI", "#606060", [("NOSAUKUMS  PK", "VARCHAR2(40)"), ("SATURS", "BLOB")],
             "starptabula BLOB ievadei"))
L.append('subgraph cluster_rel { label="Relāciju tabulas (8. uzd., XMLTable rezultāts)"; fontname="%s"; style=rounded; labeljust=l; fontsize=12; color="#404040";' % FONT)
L.append(tbl("pr", "PASUTIJUMI_REL", "#404040",
             [("NR  PK", "NUMBER(6)"), ("STATUSS", "VARCHAR2(12)"), ("DATUMS", "DATE"), ("KLIENTS", "VARCHAR2(5)"),
              ("UZVARDS", "VARCHAR2(30)"), ("PILSETA", "VARCHAR2(20)"), ("PIEGADE", "VARCHAR2(10)"),
              ("SUMMA", "NUMBER(10,2)")], "5000 rindu"))
L.append(tbl("rr", "RINDAS_REL", "#404040",
             [("NR  FK", "NUMBER(6)"), ("RINDAS_NR", "NUMBER (for ordinality)"), ("PRODUKTS", "VARCHAR2(5)"),
              ("DAUDZUMS", "NUMBER(3)"), ("CENA", "NUMBER(8,2)")], "15 002 rindas"))
L.append("}")
L.append('df -> px [label="XMLType(BLOB)" style=dotted]; df -> pj [label="JSON(BLOB)" style=dotted];')
L.append('sx -> pr [label="XMLTable"]; sx -> rr [label="XMLTable"];')
L.append('rr -> pr [label="FK  N : 1" constraint=false];')
L.append("}")
src = os.path.join(HERE, "img", "tabulas.dot")
open(src, "w", encoding="utf-8").write("\n".join(L))
subprocess.run(["dot", "-Tpng", "-Gdpi=170", src, "-o", os.path.join(HERE, "img", "tabulas.png")], check=True)
os.remove(src)
