#!/usr/bin/env python3
"""Diagrammu ģenerēšana atskaitei (Graphviz):
  * XML dokumentu koka struktūra (instances ar vērtībām)
  * XML shēmu (XSD) diagrammas ar kardinalitāti un tipiem
  * JSON dokumentu un JSON shēmu struktūra
  * Datu bāzes tabulu projekts
"""
import json
import os
import subprocess
import xml.etree.ElementTree as ET

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")
OUT = os.path.join(HERE, "img")
os.makedirs(OUT, exist_ok=True)
XS = "{http://www.w3.org/2001/XMLSchema}"
FONT = "Liberation Sans"


def render(dot_src, name):
    path = os.path.join(OUT, name)
    with open(path + ".dot", "w", encoding="utf-8") as f:
        f.write(dot_src)
    subprocess.run(["dot", "-Tpng", "-Gdpi=170", path + ".dot", "-o", path + ".png"], check=True)
    os.remove(path + ".dot")


def esc(s):
    return (str(s).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace('"', "&quot;"))


# ---------------------------------------------------------------- XML instance tree
def xml_instance_tree(xml_file, name, max_children=None):
    root = ET.parse(xml_file).getroot()
    lines = ['digraph G { rankdir=LR; nodesep=0.12; ranksep=0.35;',
             'node [shape=plaintext fontname="%s" fontsize=10]; edge [color="#333333" arrowsize=0.5];' % FONT]
    cnt = [0]

    def node(el):
        cnt[0] += 1
        nid = "n%d" % cnt[0]
        rows = ['<tr><td bgcolor="#000000" align="left"><font color="white"><b>&lt;%s&gt;</b></font></td></tr>' % esc(el.tag)]
        for k, v in el.attrib.items():
            rows.append('<tr><td bgcolor="#ebebeb" align="left"><font color="#000000">@%s = %s</font></td></tr>' % (esc(k), esc(v)))
        txt = (el.text or "").strip()
        if txt and len(el) == 0:
            rows.append('<tr><td bgcolor="#ffffff" align="left">%s</td></tr>' % esc(txt))
        lines.append('%s [label=<<table border="0" cellborder="1" cellspacing="0" cellpadding="3">%s</table>>];'
                     % (nid, "".join(rows)))
        kids = list(el)
        shown = kids if max_children is None else kids[:max_children]
        for c in shown:
            cid = node(c)
            lines.append("%s -> %s;" % (nid, cid))
        if max_children is not None and len(kids) > max_children:
            cnt[0] += 1
            lines.append('n%d [label="... vēl %d" fontcolor="#555555"]; %s -> n%d [style=dashed];'
                         % (cnt[0], len(kids) - max_children, nid, cnt[0]))
        return nid

    node(root)
    lines.append("}")
    render("\n".join(lines), name)


# ---------------------------------------------------------------- XSD diagram
def xsd_diagram(xsd_file, root_name, name):
    t = ET.parse(xsd_file).getroot()
    glob = {e.get("name"): e for e in t.findall(XS + "element")}
    lines = ['digraph G { rankdir=LR; nodesep=0.15; ranksep=0.45;',
             'node [shape=plaintext fontname="%s" fontsize=10]; edge [color="#000000" arrowsize=0.6 fontname="%s" fontsize=9];' % (FONT, FONT)]

    def card(ref_el):
        mi = ref_el.get("minOccurs", "1")
        ma = ref_el.get("maxOccurs", "1")
        ma = "∞" if ma == "unbounded" else ma
        return "" if (mi, ma) == ("1", "1") else "%s..%s" % (mi, ma)

    def simple_type(st):
        r = st.find(XS + "restriction")
        if r is None:
            return "simpleType"
        base = r.get("base", "").replace("xs:", "")
        enums = [x.get("value") for x in r.findall(XS + "enumeration")]
        mins = r.find(XS + "minInclusive")
        maxs = r.find(XS + "maxInclusive")
        if enums:
            return "%s {%s}" % (base, ", ".join(enums))
        if mins is not None:
            return "%s [%s..%s]" % (base, mins.get("value"), maxs.get("value") if maxs is not None else "")
        return base

    def attr_desc(a):
        typ = a.get("type")
        if typ is None:
            st = a.find(XS + "simpleType")
            typ = simple_type(st) if st is not None else "?"
        return "@%s : %s%s" % (a.get("name"), typ.replace("xs:", ""), "" if a.get("use") == "required" else " (neobl.)")

    def draw(ename):
        el = glob[ename]
        rows = ['<tr><td bgcolor="#000000" align="left"><font color="white"><b>%s</b></font></td></tr>' % esc(ename)]
        children = []
        ct = el.find(XS + "complexType")
        if el.get("type"):
            rows.append('<tr><td align="left" bgcolor="#ffffff">%s</td></tr>' % esc(el.get("type").replace("xs:", "")))
        elif ct is not None:
            sc = ct.find(XS + "simpleContent")
            if sc is not None:
                ext = sc.find(XS + "extension")
                rows.append('<tr><td align="left" bgcolor="#ffffff">saturs: %s</td></tr>' % esc(ext.get("base").replace("xs:", "")))
                attrs = ext.findall(XS + "attribute")
            else:
                attrs = ct.findall(XS + "attribute")
                seq = ct.find(XS + "sequence")
                if seq is not None:
                    children = seq.findall(XS + "element")
                    rows.append('<tr><td align="left" bgcolor="#f5f5f5"><i>sequence (%d)</i></td></tr>' % len(children))
                elif not attrs:
                    rows.append('<tr><td align="left" bgcolor="#f5f5f5"><i>tukšs</i></td></tr>')
            for a in attrs:
                rows.append('<tr><td align="left" bgcolor="#ebebeb">%s</td></tr>' % esc(attr_desc(a)))
        lines.append('%s [label=<<table border="0" cellborder="1" cellspacing="0" cellpadding="3">%s</table>>];'
                     % (ename, "".join(rows)))
        for c in children:
            ref = c.get("ref")
            draw(ref)
            lines.append('%s -> %s [label="%s"];' % (ename, ref, card(c)))

    draw(root_name)
    lines.append("}")
    render("\n".join(lines), name)


# ---------------------------------------------------------------- JSON trees
def json_instance_tree(json_file, name, max_items=2):
    data = json.load(open(json_file, encoding="utf-8"))
    lines = ['digraph G { rankdir=LR; nodesep=0.12; ranksep=0.35;',
             'node [shape=plaintext fontname="%s" fontsize=10]; edge [color="#333333" arrowsize=0.5];' % FONT]
    cnt = [0]

    def node(key, val):
        cnt[0] += 1
        nid = "j%d" % cnt[0]
        if isinstance(val, dict):
            rows = ['<tr><td bgcolor="#000000" align="left"><font color="white"><b>%s { }</b></font></td></tr>' % esc(key)]
            kids = []
            for k, v in val.items():
                if isinstance(v, (dict, list)):
                    kids.append((k, v))
                else:
                    rows.append('<tr><td bgcolor="#ffffff" align="left">"%s": %s</td></tr>' % (esc(k), esc(json.dumps(v, ensure_ascii=False))))
            lines.append('%s [label=<<table border="0" cellborder="1" cellspacing="0" cellpadding="3">%s</table>>];' % (nid, "".join(rows)))
            for k, v in kids:
                lines.append("%s -> %s;" % (nid, node(k, v)))
        else:  # list
            scalars = [x for x in val if not isinstance(x, (dict, list))]
            rows = ['<tr><td bgcolor="#404040" align="left"><font color="white"><b>%s [ %d ]</b></font></td></tr>' % (esc(key), len(val))]
            if scalars:
                rows.append('<tr><td bgcolor="#f5f5f5" align="left">%s</td></tr>' % esc(json.dumps(scalars, ensure_ascii=False)))
            lines.append('%s [label=<<table border="0" cellborder="1" cellspacing="0" cellpadding="3">%s</table>>];' % (nid, "".join(rows)))
            objs = [x for x in val if isinstance(x, (dict, list))]
            for i, v in enumerate(objs[:max_items]):
                lines.append("%s -> %s;" % (nid, node("[%d]" % i, v)))
            if len(objs) > max_items:
                cnt[0] += 1
                lines.append('j%d [label="... vēl %d" fontcolor="#555555"]; %s -> j%d [style=dashed];' % (cnt[0], len(objs) - max_items, nid, cnt[0]))
        return nid

    node("(sakne)", data)
    lines.append("}")
    render("\n".join(lines), name)


def json_schema_diagram(schema_file, name):
    s = json.load(open(schema_file, encoding="utf-8"))
    lines = ['digraph G { rankdir=LR; nodesep=0.15; ranksep=0.45;',
             'node [shape=plaintext fontname="%s" fontsize=10]; edge [color="#000000" arrowsize=0.6 fontname="%s" fontsize=9];' % (FONT, FONT)]
    cnt = [0]

    def desc(p):
        t = p.get("type")
        extra = ""
        if "enum" in p:
            extra = " {%s}" % ", ".join(p["enum"])
        if "minimum" in p:
            extra += " [%s..%s]" % (p["minimum"], p.get("maximum", ""))
        return "%s%s" % (t, extra)

    def obj(title, sch):
        cnt[0] += 1
        nid = "s%d" % cnt[0]
        req = set(sch.get("required", []))
        rows = ['<tr><td bgcolor="#000000" align="left"><font color="white"><b>%s : object</b></font></td></tr>' % esc(title)]
        kids = []
        for k, p in sch.get("properties", {}).items():
            mark = "*" if k in req else ""
            if p.get("type") == "object":
                kids.append((k + mark, p, "object"))
            elif p.get("type") == "array":
                it = p.get("items", {})
                if it.get("type") == "object":
                    kids.append((k + mark, it, "array"))
                else:
                    rows.append('<tr><td bgcolor="#f5f5f5" align="left">%s : array of %s</td></tr>' % (esc(k + mark), esc(it.get("type"))))
            else:
                rows.append('<tr><td bgcolor="#ffffff" align="left">%s : %s</td></tr>' % (esc(k + mark), esc(desc(p))))
        lines.append('%s [label=<<table border="0" cellborder="1" cellspacing="0" cellpadding="3">%s</table>>];' % (nid, "".join(rows)))
        for k, p, kind in kids:
            cid = obj(k, p)
            lines.append('%s -> %s [label="%s"];' % (nid, cid, "0..∞ (array)" if kind == "array" else "1"))
        return nid

    obj("dokuments", s)
    lines.append("}")
    render("\n".join(lines), name)


# ---------------------------------------------------------------- DB design
def db_design():
    def tbl(nid, title, color, cols):
        rows = ['<tr><td bgcolor="%s" colspan="2"><font color="white"><b>%s</b></font></td></tr>' % (color, esc(title))]
        for c, t in cols:
            rows.append('<tr><td align="left">%s</td><td align="left"><font color="#333333">%s</font></td></tr>' % (esc(c), esc(t)))
        return '%s [label=<<table border="0" cellborder="1" cellspacing="0" cellpadding="4">%s</table>>];' % (nid, "".join(rows))

    L = ['digraph G { rankdir=TB; nodesep=0.3; ranksep=0.6; compound=true;',
         'node [shape=plaintext fontname="%s" fontsize=10]; edge [fontname="%s" fontsize=9 color="#333333"];' % (FONT, FONT)]
    L.append('subgraph cluster_xml { label="XML glabāšana (XMLType, BINARY XML + XML shēma)"; fontname="%s"; style=rounded; color="#000000";' % FONT)
    L.append(tbl("vx", "VIESNICAS_XML  (of XMLType)", "#000000",
                 [("OBJECT_VALUE", "XMLType: viesnica.xsd#viesnica"), ("(SYS_NC_OID$)", "RAW(16) objekta id")]))
    L.append(tbl("rx", "REZERVACIJAS_XML", "#000000",
                 [("ID  PK", "NUMBER"), ("IELADES_VEIDS", "VARCHAR2(10)"), ("IELADES_LAIKS", "TIMESTAMP"),
                  ("DOKUMENTS", "XMLType: rezervacija.xsd#rezervacija")]))
    L.append(tbl("xf", "XML_FAILI", "#606060", [("FAILS  PK", "VARCHAR2(60)"), ("SATURS", "BLOB")]))
    L.append("}")
    L.append('subgraph cluster_json { label="JSON glabāšana (JSON tips, OSON + JSON shēma)"; fontname="%s"; style=rounded; color="#000000";' % FONT)
    L.append(tbl("vj", "VIESNICAS_JSON", "#000000",
                 [("ID  PK", "VARCHAR2(10)"), ("DOKUMENTS", "JSON VALIDATE viesnica.schema")]))
    L.append(tbl("rj", "REZERVACIJAS_JSON", "#000000",
                 [("ID  PK", "NUMBER"), ("IELADES_VEIDS", "VARCHAR2(10)"), ("IELADES_LAIKS", "TIMESTAMP"),
                  ("DOKUMENTS", "JSON VALIDATE rezervacija.schema")]))
    L.append(tbl("jf", "JSON_FAILI", "#606060", [("FAILS  PK", "VARCHAR2(60)"), ("SATURS", "BLOB")]))
    L.append("}")
    L.append('subgraph cluster_rel { label="Relāciju tabulas (8. uzd., XMLTable rezultāts)"; fontname="%s"; style=rounded; color="#404040";' % FONT)
    L.append(tbl("vr", "VIESNICAS_REL", "#404040",
                 [("ID  PK", "VARCHAR2(10)"), ("ZVAIGZNES", "NUMBER(1)"), ("NOSAUKUMS", "VARCHAR2(60)"),
                  ("IELA, PILSETA, PASTA_INDEKSS, VALSTS", "VARCHAR2"), ("EPASTS", "VARCHAR2(60)")]))
    L.append(tbl("nr", "NUMURI_REL", "#404040",
                 [("VIESNICA_ID  PK, FK", "VARCHAR2(10)"), ("NR  PK", "NUMBER(4)"), ("TIPS", "VARCHAR2(20)"),
                  ("STAVS, VIETAS", "NUMBER(2)"), ("CENA", "NUMBER(8,2)"), ("ERTIBU_SKAITS", "NUMBER(2)")]))
    L.append(tbl("rr", "REZERVACIJAS_REL", "#404040",
                 [("ID", "VARCHAR2(10)"), ("STATUSS", "VARCHAR2(20)"), ("VIESNICA_ID, NUMURA_NR", "loģiska saite"),
                  ("VARDS, UZVARDS, VALSTS", "VARCHAR2(30)"), ("IERASANAS, IZBRAUKSANA", "DATE"),
                  ("NAKTIS, VIESU_SKAITS", "NUMBER"), ("SUMMA", "NUMBER(10,2)")]))
    L.append(tbl("tn", "«object type» T_NUMURS", "#404040",
                 [("VIESNICA_ID, NR, TIPS, VIETAS, CENA", "atribūti"), ("CENA_AR_PVN()", "return NUMBER"),
                  ("KA_XML()", "return XMLType"), ("KA_JSON()", "return VARCHAR2 (JSON)")]))
    L.append("}")
    L.append(tbl("ml", "ATRDARBIBAS_MERIJUMI", "#404040",
                 [("ID  PK", "NUMBER identity"), ("KODS, VALODA, FUNKCIJA", "VARCHAR2"), ("MERIJUMA_NR, RINDAS", "NUMBER"),
                  ("LAIKS_MS, CPU_MS", "NUMBER"), ("LOGISKIE_LASIJUMI", "NUMBER")]))
    L.append(tbl("ks", "ATRDARBIBAS_KOPSAVILKUMS", "#404040",
                 [("KODS", "VARCHAR2"), ("XML_/JSON_FUNKCIJA", "VARCHAR2"), ("XML_/JSON_MED/VID/MIN/MAX_MS", "NUMBER"),
                  ("ATTIECIBA_XML_JSON", "NUMBER"), ("ATRAKA", "XML | JSON")]))
    L.append('rx -> vx [label="viesnica_id = @id\\n(loģiska saite dokumentos)" style=dashed];')
    L.append('rj -> vj [label="$.viesnica_id = $.id" style=dashed];')
    L.append('xf -> vx [label="BLOB ievade" style=dotted]; jf -> vj [label="BLOB ievade" style=dotted];')
    L.append('vx -> vr [label="XMLTable" color="#000000"]; vx -> nr [label="XMLTable" color="#000000"]; rx -> rr [label="XMLTable" color="#000000"];')
    L.append('nr -> vr [label="FK"]; nr -> tn [label="objektu skats\\nV_NUMURI_OBJ" style=dashed];')
    L.append('ml -> ks [label="agregācija (13. uzd.)"];')
    L.append("}")
    render("\n".join(L), "db_projekts")


if __name__ == "__main__":
    xml_instance_tree(os.path.join(ROOT, "xml/viesnica.xml"), "xml_viesnica_koks", max_children=None)
    xml_instance_tree(os.path.join(ROOT, "xml/rezervacija.xml"), "xml_rezervacija_koks")
    xsd_diagram(os.path.join(ROOT, "xml/viesnica.xsd"), "viesnica", "xsd_viesnica")
    xsd_diagram(os.path.join(ROOT, "xml/rezervacija.xsd"), "rezervacija", "xsd_rezervacija")
    json_instance_tree(os.path.join(ROOT, "json/viesnica.json"), "json_viesnica_koks", max_items=3)
    json_instance_tree(os.path.join(ROOT, "json/rezervacija.json"), "json_rezervacija_koks")
    json_schema_diagram(os.path.join(ROOT, "json/viesnica.schema.json"), "jsonschema_viesnica")
    json_schema_diagram(os.path.join(ROOT, "json/rezervacija.schema.json"), "jsonschema_rezervacija")
    db_design()
    print("diagrammas gatavas:", sorted(os.listdir(OUT)))
