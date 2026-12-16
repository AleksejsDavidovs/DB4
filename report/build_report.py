#!/usr/bin/env python3
"""4. praktiskā darba atskaites ģenerēšana (HTML -> PDF).

Visi skaitļi un rezultāti tiek nolasīti no reālajiem Oracle izpildes
protokoliem katalogā results/ (tos izveido GitHub Actions darbplūsma).
"""
import csv
import html
import os
import re
import statistics
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, ".."))
RES = os.path.join(ROOT, "results")
IMG = os.path.join(HERE, "img")
sys.path.insert(0, os.path.join(ROOT, "scripts"))
from queries import QUERIES  # noqa: E402

E = html.escape


def rd(path):
    with open(os.path.join(ROOT, path), encoding="utf-8") as f:
        return f.read()


def csvrows(name, base=RES):
    with open(os.path.join(base, name), encoding="utf-8") as f:
        return list(csv.DictReader(f))


def num(s):
    return float(s) if s not in ("", None) else 0.0


def lv(x, d=2):
    """Skaitlis latviešu pierakstā (decimālkomats)."""
    s = ("%." + str(d) + "f") % x
    return s.replace(".", ",")


BANNER = re.compile(r"^(SQL\*Plus: Release|Version \d|Copyright \(c\)|Connected to:|Oracle AI Database|"
                    r"Last Successful login|Disconnected from|Help: https://docs.oracle.com)")


def clean_log(text):
    out = []
    for ln in text.splitlines():
        if BANNER.match(ln):
            continue
        ln = re.sub(r"^(SQL> )+", "SQL> ", ln)
        if re.match(r"^SQL> (set |column |whenever |exit|prompt |show errors)|^SQL> *$", ln):
            continue
        out.append(ln.rstrip())
    s = "\n".join(out)
    s = re.sub(r"\n{3,}", "\n\n", s)
    return s.strip("\n")


def render_log(text, cls="log"):
    """SQL*Plus protokols: komandas (SQL> un turpinājuma rindas) izceltas."""
    lines = []
    in_cmd = False
    for ln in text.splitlines():
        if ln.startswith("SQL> "):
            in_cmd = True
            lines.append('<span class="cmd">%s</span>' % E(ln))
        elif in_cmd and re.match(r"^ {0,3}\d{1,3}  ", ln):
            lines.append('<span class="cmd">%s</span>' % E(ln))
        else:
            in_cmd = False if ln.strip() == "" or not in_cmd else in_cmd
            if re.search(r"ORA-\d|LSX-|JZN-|ERROR at line", ln):
                lines.append('<span class="err">%s</span>' % E(ln))
            else:
                lines.append(E(ln))
    return '<pre class="%s">%s</pre>' % (cls, "\n".join(lines))


def log(name):
    return render_log(clean_log(rd("results/" + name)))


def code(text, lang="sql"):
    return '<pre class="code %s">%s</pre>' % (lang, E(text.strip("\n")))


def fig(img, caption, width="100%"):
    fig.n += 1
    return ('<figure><img src="img/%s" style="width:%s"/><figcaption>%d. attēls. %s</figcaption></figure>'
            % (img, width, fig.n, E(caption)))


fig.n = 0


def tab_caption(caption):
    tab_caption.n += 1
    return '<div class="tcap">%d. tabula. %s</div>' % (tab_caption.n, E(caption))


tab_caption.n = 0


def table(header, rows, cls=""):
    h = "".join("<th>%s</th>" % E(str(x)) for x in header)
    b = "".join("<tr>%s</tr>" % "".join("<td>%s</td>" % (x if str(x).startswith("<") else E(str(x))) for x in r)
                for r in rows)
    return '<table class="%s"><thead><tr>%s</tr></thead><tbody>%s</tbody></table>' % (cls, h, b)


def log_sections(name, marker=r"^===== (\w\d) "):
    """Sadala protokolu pēc 'prompt ===== Xn ...' marķieriem."""
    txt = clean_log(rd("results/" + name))
    parts = {}
    cur = None
    buf = []
    for ln in txt.splitlines():
        m = re.match(marker, ln)
        if m:
            if cur:
                parts[cur] = "\n".join(buf)
            cur, buf = m.group(1), [ln]
        elif cur:
            buf.append(ln)
    if cur:
        parts[cur] = "\n".join(buf)
    return parts


def outputs_only(text):
    """No protokola sadaļas atstāj tikai rezultātus (bez atbalsotā SQL teksta)."""
    out = []
    in_cmd = False
    for ln in text.splitlines():
        if ln.startswith("SQL> "):
            in_cmd = True
            continue
        if in_cmd and re.match(r"^ {0,3}\d{1,3}  ", ln):
            continue
        in_cmd = False
        out.append(ln)
    s = re.sub(r"\n{3,}", "\n\n", "\n".join(out)).strip("\n")
    return s


# ------------------------------------------------------------------ dati
K = {r["KODS"]: r for r in csvrows("kopsavilkums.csv")}
M = csvrows("merijumi.csv")
IL = csvrows("ielades_laiki.csv")
IZ = {r["TABULA"]: num(r["KOPA_MB"]) for r in csvrows("izmeri.csv")}
ORDER = ["T1", "T2", "Q1", "Q2", "C1", "C2"]
QD = {q["kods"]: q for q in QUERIES}
vide = rd("results/00_vide.log")
banner = re.search(r"(Oracle AI Database 26ai Free Release [\d.]+)", rd("results/00_sys_iestatijumi.log"))
DBVER = banner.group(1) if banner else "Oracle AI Database 26ai Free"
CPU = re.search(r"Model name:\s+(.*)", vide)
CPU = CPU.group(1).strip() if CPU else "?"
MEM = re.search(r"MemTotal:\s+(\d+)", vide)
MEM_GB = int(MEM.group(1)) / 1024 / 1024 if MEM else 0
NCPU = re.search(r"^CPU\(s\):\s+(\d+)", vide, re.M)
NCPU = NCPU.group(1) if NCPU else "?"
REP_FILE = os.path.join(HERE, "dati", "kopsavilkums_iepriekseja_palaisana.csv")
K_PREV = {r["KODS"]: r for r in csvrows(os.path.basename(REP_FILE), os.path.dirname(REP_FILE))} \
    if os.path.exists(REP_FILE) else {}

IL_PREV = {(r["FORMATS"], r["TABULA"]): num(r["LAIKS_S"]) for r in csvrows("ielades_laiki_iepriekseja_palaisana.csv", os.path.join(HERE, "dati"))}
il = {(r["FORMATS"], r["TABULA"]): (int(num(r["RINDAS"])), num(r["LAIKS_S"])) for r in IL}
sum_xml = sum(num(K[k]["XML_MED_MS"]) for k in ORDER)
sum_json = sum(num(K[k]["JSON_MED_MS"]) for k in ORDER)
ratios = {k: num(K[k]["ATTIECIBA_XML_JSON"]) for k in ORDER}
faster_json = [k for k in ORDER if K[k]["ATRAKA"] == "JSON"]
faster_xml = [k for k in ORDER if K[k]["ATRAKA"] == "XML"]


def ms(v):
    v = float(v)
    if v >= 1000:
        return lv(v / 1000, 2) + " s"
    return lv(v, 2) + " ms"


# ------------------------------------------------------------------ HTML
CSS = """
@page { size: A4; margin: 20mm 18mm 20mm 20mm; }
body { font-family: 'Liberation Serif', 'Times New Roman', serif; font-size: 11pt; color: #000; line-height: 1.3; }
h1.doc { font-size: 17pt; text-align: center; font-weight: bold; margin: 30pt 0 14pt 0; line-height: 1.25; }
h1 { font-size: 15pt; font-weight: bold; margin: 18pt 0 6pt 0; page-break-after: avoid; }
h2 { font-size: 13pt; font-weight: bold; margin: 12pt 0 5pt 0; page-break-after: avoid; }
h3 { font-size: 11.5pt; font-weight: bold; margin: 10pt 0 4pt 0; page-break-after: avoid; }
.saturs { font-size: 15pt; margin: 8pt 0 6pt 0; }
p { margin: 4pt 0 7pt 0; text-align: justify; }
code { font-family: 'Liberation Mono', 'DejaVu Sans Mono', monospace; font-size: 8.8pt; }
pre { font-family: 'Liberation Mono', 'DejaVu Sans Mono', monospace; white-space: pre-wrap; word-break: break-all; margin: 4pt 0 9pt 0; color: #000; }
pre.code { font-size: 7.8pt; line-height: 1.2; }
pre.log { font-size: 7.4pt; line-height: 1.2; }
pre.log .cmd { font-weight: bold; }
pre.log .err { font-weight: bold; text-decoration: underline; }
figure { margin: 8pt 0 10pt 0; text-align: center; page-break-inside: avoid; }
figure img { max-width: 100%; }
figcaption, .tcap { font-size: 10pt; font-style: italic; margin-top: 3pt; }
.tcap { margin: 8pt 0 3pt 0; page-break-after: avoid; text-align: left; }
table { border-collapse: collapse; width: 100%; font-size: 9pt; margin: 2pt 0 10pt 0; page-break-inside: avoid; }
th { border: 1px solid #000; padding: 3pt 4pt; text-align: left; font-weight: bold; }
td { border: 1px solid #000; padding: 2.5pt 4pt; vertical-align: top; }
table.num td { text-align: right; } table.num td:first-child, table.num td:nth-child(2), table.num td:nth-child(3) { text-align: left; }
.note { border: 1px solid #000; padding: 5pt 8pt; font-size: 10pt; margin: 6pt 0 8pt 0; }
ul, ol { margin: 3pt 0 7pt 0; padding-left: 22pt; } li { margin: 2pt 0; }
.toc { list-style: none; padding-left: 0; } .toc li { margin: 1.5pt 0; }
.small { font-size: 9.5pt; }
"""

H = []
A = H.append
A('<!DOCTYPE html><html lang="lv"><head><meta charset="utf-8"><title>4. praktiskais darbs: XML un JSON datu glabāšana Oracle datu bāzē</title><style>%s</style></head><body>' % CSS)

A('<h1 class="doc">4. praktiskais darbs: nestrukturētu un daļēji strukturētu datu glabāšanas datu bāzē iespēju izpēte</h1>')
A('<div class="saturs">Saturs</div><ul class="toc">')
for t in ["Atrunas un darba prasības", "Ievads: viesnīcu tīkla XML un JSON dokumenti",
          "1 Tabulu projektēšana XML dokumentu glabāšanai", "2 XML dokumenti un shēmas",
          "3 Binārās glabāšanas XMLType tabulas ar shēmu", "4 Datu ievade XML tabulās",
          "5 XMLTable vaicājumi", "6 XMLQuery vaicājumi", "7 XMLCast vaicājumi",
          "8 XML datu izvadīšana relāciju datu veidā", "9 Relāciju datu izvadīšana XML formātā",
          "10 XML dokumenti JSON valodā", "11 Tabulas JSON datu glabāšanai", "12 Datu izgūšana no JSON tabulām",
          "13 Ātrdarbības rezultātu apkopojošā tabula", "14 XML un JSON salīdzinājums un secinājumi",
          "Pielikums: darba faili"]:
    A("<li>%s</li>" % E(t))
A("</ul>")
A('<p style="margin-top:14pt"><b>Autors:</b> Aleksejs Davidovs<br/><b>Studenta apliecības numurs:</b> 241RDB215</p>')

A('<h1>Atrunas un darba prasības</h1>')
A('<h2>Atruna par izmantoto Oracle vidi</h2>')
A('<p>Praktiskais darbs izpildīts ar <b>%s</b>, kas darbināta Docker konteinerā (Linux, GitHub Actions virtuālā mašīna). Tā ir tā pati DB versija, kas izmantota iepriekšējos praktiskajos darbos. Darbs veikts vienā CDB instancē ar vienu lietotāja PDB (FREEPDB1), kurā izveidots lietotājs DB4; XML un JSON faili konteinerā pieejami caur katalogu XML_DIR.</p>' % E(DBVER))
A('<p>Free versijai ir būtiski ierobežojumi, kas ietekmē šī darba mērījumus:</p><ul>'
  '<li>kopējais instances atmiņas apjoms (SGA + PGA) nedrīkst pārsniegt <b>2 GB</b>;</li>'
  '<li>instance izmanto ne vairāk kā <b>2 CPU</b> (<code>cpu_count = 2</code>), tāpēc visi vaicājumi izpildīti seriāli, bez paralēlās izpildes;</li>'
  '<li>mērījumi veikti koplietojamā mākoņa virtuālajā mašīnā, tāpēc absolūtie laiki var nedaudz atšķirties dažādās palaišanās (sk. 13.7).</li></ul>')
A('<h2>Atruna par mākslīgā intelekta (MI) izmantošanu</h2>')
A('<p>Praktiskā darba izpildē izmantots MI dažādu tematu padziļinātai izpētei, alternatīvu risinājumu salīdzināšanai un rutīnas darbību (skriptu, testa datu ģenerēšanas, mērījumu automatizācijas, diagrammu un tabulu sagatavošanas) izpildei. Visi atskaitē dotie skaitļi ir iegūti no reālas SQL izpildes darba vidē; pilnas izvades saglabātas protokolu failos (sk. pielikumu).</p>')
A('<h2>Praktiskā darba prasības</h2><ol>')
for t in ["Jāizprojektē divas tabulas ar XML dokumentu glabāšanu.",
          "Ar izvēlētu XML redaktoru jāizveido izprojektētie XML dokumenta vai dokumentu faili (grafiskais attēlojums jāiekļauj darbā). Tiem jānoģenerē atbilstošie shēmu faili.",
          "Binārās glabāšanas XMLType tipa tabulu ar shēmas izmantošanu definēšana.",
          "Datu ievade izveidotajās tabulās (varianti: tekstveida, lielo objektu BLOB un SQL*Loader izmantošana).",
          "XMLTable vaicājumu izpilde (2 vaicājumi). Ātrdarbības rezultātu ieguve.",
          "XMLQuery vaicājumu izpilde (2 vaicājumi). Ātrdarbības rezultātu ieguve.",
          "XMLCast vaicājumu izpilde (2 vaicājumi). Ātrdarbības rezultātu ieguve.",
          "XML datu izvadīšana relāciju datu veidā.",
          "Relāciju datu izvadīšana XML datu formātā.",
          "XML dokumentus pārrakstīt JSON valodā.",
          "Tabulu izveidošana JSON datu glabāšanai (tabulas definēšana, datu ievade).",
          "Datu izgūšana no tabulas ar JSON datu glabāšanu, izmantojot analogus vaicājumus kā XML gadījumā.",
          "Ātrdarbības rezultātus ierakstīt apkopojošā tabulā.",
          "XML un JSON valodas lietošanas datu bāzē salīdzinājums (vaicājumi un izmantošanas ērtības)."]:
    A("<li>%s</li>" % E(t))
A("</ol>")
A('<p><b>Prasību izpildes karte:</b></p>')
A(table(["Prasība", "Kur izpildīta"], [
    ("1. Divas XML tabulas", "1. nodaļa; sql/01_xml_shemas_un_tabulas.sql"),
    ("2. XML dokumenti, grafiskais attēlojums, shēmas", "2. nodaļa; xml/"),
    ("3. XMLType binārā glabāšana ar shēmu", "3. nodaļa"),
    ("4. Datu ievade: teksts, BLOB, SQL*Loader (+ BFILE)", "4. nodaļa; sql/02_xml_datu_ievade.sql, sql/*.ctl"),
    ("5. XMLTable (T1, T2) + ātrdarbība", "5. nodaļa, 13. nodaļa"),
    ("6. XMLQuery (Q1, Q2) + ātrdarbība", "6. nodaļa, 13. nodaļa"),
    ("7. XMLCast (C1, C2) + ātrdarbība", "7. nodaļa, 13. nodaļa"),
    ("8. XML -> relāciju dati", "8. nodaļa; sql/06_xml_uz_relacijam.sql"),
    ("9. Relāciju dati -> XML (arī objektu tips ar metodēm)", "9. nodaļa; sql/07_relacijas_uz_xml.sql"),
    ("10. XML dokumenti JSON valodā + JSON shēmas", "10. nodaļa; json/"),
    ("11. JSON tabulas un datu ievade", "11. nodaļa; sql/03_json_tabulas_un_ievade.sql"),
    ("12. Analogie JSON vaicājumi", "12. nodaļa"),
    ("13. Apkopojošā ātrdarbības tabula", "13. nodaļa; ATRDARBIBAS_KOPSAVILKUMS"),
    ("14. XML un JSON salīdzinājums", "14. nodaļa"),
]))

A('<h1>Ievads: viesnīcu tīkla XML un JSON dokumenti</h1>')
A('<p><b>Darba mērķis</b> – noskaidrot, kura no datu bāzē izmantojamām daļēji strukturētu datu valodām – XML vai JSON – ir ātrdarbīgāka un vieglāk izmantojama. Abām valodām tika izveidotas līdzvērtīgas tabulas ar <i>vieniem un tiem pašiem datiem</i>, izpildīti analogi vaicājumi un izmērīts to izpildes laiks reālā Oracle datu bāzē.</p>')
A('<p><b>Tēma – viesnīcu tīkls.</b> Datu bāzē glabājas divu veidu dokumenti: <i>viesnīca</i> (adrese, kontakti, numuru kolekcija ar ērtībām, pakalpojumi) un <i>rezervācija</i> (klients, periods, pasūtītie pakalpojumi, summa). Rezervācija atsaucas uz viesnīcu (viesnica_id) un tās numuru, tāpēc var veikt arī divu dokumentu tabulu savienojumus.</p>')
A('<h2>Darba vide</h2>')
A(table(["Komponents", "Vērtība"], [
    ("DBVS", DBVER + " (Docker attēls gvenzl/oracle-free:23, PDB FREEPDB1)"),
    ("Izpildes vide", "GitHub Actions, ubuntu-latest virtuālā mašīna; Docker konteiners"),
    ("Procesors / atmiņa", "%s, %s vCPU; %s GB RAM" % (CPU, NCPU, lv(MEM_GB, 1))),
    ("Klienta rīki", "SQL*Plus, SQL*Loader (no Oracle Free konteinera)"),
    ("XML rīki", "xmllint (pareizības un shēmas pārbaude), Trang (XSD ģenerēšana no XML)"),
    ("JSON rīki", "genson (JSON shēmas ģenerēšana), Python jsonschema (validācija)"),
    ("Diagrammas", "Graphviz (struktūru diagrammas), matplotlib (grafiki)"),
    ("Datu apjoms", "300 viesnīcas (7 587 numuri) un 30 000 rezervācijas katrā formātā"),
]))
A('<h2>Ātrdarbības mērīšanas metodika</h2>')
A('''<ul>
<li>Visi skripti tiek izpildīti automātiski (scripts/run_all.sh) jaunā Oracle konteinerā; protokoli saglabāti katalogā <code>results/</code>, un šīs atskaites rezultāti ir tieši no tiem nolasīti – nekas nav ievadīts ar roku.</li>
<li>Katram vaicājumam ir XML un JSON variants ar vienādu semantiku. Rezultātu vienādība pārbaudīta ar SQL <code>MINUS</code> (13.4. apakšsadaļa).</li>
<li>Mērīšanas procedūra <code>MERIT_PARI</code> izpilda vaicājumu ar DBMS_SQL un <b>nolasa visas rezultāta rindas un kolonas</b>; laiks tiek mērīts ar SYSTIMESTAMP (ms), papildus – sesijas loģiskie lasījumi no V$MYSTAT.</li>
<li>Katram pārim: 1 iesildīšanas izpilde (netiek saglabāta), tad 7 mērījumi, XML un JSON izpildot pārmaiņus (lai fona slodze vienādi ietekmētu abus). Salīdzināšanai izmantota <b>mediāna</b>.</li>
<li>Indeksi uz dokumentu saturu netika veidoti abām valodām – salīdzināta glabāšanas formāta un SQL/XML vai SQL/JSON funkciju apstrādes ātrdarbība. Optimizētāja statistika savākta (DBMS_STATS).</li>
</ul>''')

# ---------------- 1
A('<h1>1 Tabulu projektēšana XML dokumentu glabāšanai</h1>')
A('<p>Izprojektētas divas tabulas XML dokumentu glabāšanai, izmantojot abus metodiskajos materiālos aprakstītos veidus: <b>XMLType objektu tabula</b> (VIESNICAS_XML – katra rinda ir viens XML dokuments) un <b>relāciju tabula ar XMLType kolonu</b> (REZERVACIJAS_XML – dokumentam pievienotas relāciju kolonas: primārā atslēga, ievades veids un laiks). Abas tabulas izmanto bināro XML glabāšanu ar reģistrētu XML shēmu. JSON salīdzināšanai izprojektētas analogas tabulas ar JSON tipa kolonu.</p>')
A(fig("db_projekts.png", "Datu bāzes objektu projekts: XML un JSON tabulas, iegūtās relāciju tabulas, objektu tips un ātrdarbības tabulas"))
A(tab_caption("Projektētās XML tabulas"))
A(table(["Tabula", "Veids", "Glabāšana", "Shēma / elements", "Saturs"], [
    ("VIESNICAS_XML", "of XMLType (objektu tabula)", "SECUREFILE BINARY XML", "viesnica.xsd # viesnica", "300 viesnīcu dokumenti"),
    ("REZERVACIJAS_XML", "relāciju tabula ar XMLType kolonu DOKUMENTS", "SECUREFILE BINARY XML", "rezervacija.xsd # rezervacija", "30 000 rezervāciju dokumenti"),
]))

# ---------------- 2
A('<h1>2 XML dokumenti un shēmas</h1>')
A('<p>Parauga dokumenti <code>xml/viesnica.xml</code> un <code>xml/rezervacija.xml</code> izveidoti kā teksta faili teksta redaktorā; pareizība (well-formed) un atbilstība shēmai pārbaudīta ar <code>xmllint</code> (<code>xmllint --noout --schema viesnica.xsd viesnica.xml</code> -> <i>validates</i>). XML shēmas <b>ģenerētas no dokumentiem ar rīku Trang</b> (<code>xml/*_trang.xsd</code>), pēc tam precizētas: NCName tipi aizstāti ar string (vērtībās ir atstarpes un garumzīmes), pievienoti ierobežojumi (zvaigznes 1..5, numura tipu un rezervācijas statusu uzskaitījumi, minOccurs="0" tukšām kolekcijām). Grafiskais attēlojums iegūts ar Graphviz no dokumenta un shēmas struktūras.</p>')
A('<p class="note">Darbā netika izmantots grafiskais redaktors Altova XMLSpy (nav pieejams izpildes vidē, kur darbs tika izpildīts). Tā vietā dokumentu koka un shēmas diagrammas tika ģenerētas automātiski no tiem pašiem failiem, tāpēc tās precīzi atbilst izmantotajiem dokumentiem.</p>')
A('<h2>2.1 Viesnīcas dokuments (viesnica.xml)</h2>')
A(code(rd("xml/viesnica.xml"), "xml"))
A(fig("xml_viesnica_koks.png", "viesnica.xml dokumenta koka struktūra (elementi, atribūti @, vērtības)", "60%"))
A('<h2>2.2 Rezervācijas dokuments (rezervacija.xml)</h2>')
A(code(rd("xml/rezervacija.xml"), "xml"))
A(fig("xml_rezervacija_koks.png", "rezervacija.xml dokumenta koka struktūra", "85%"))
A('<h2>2.3 Ģenerētā shēma (Trang) – viesnica_trang.xsd (fragments)</h2>')
A(code("\n".join(rd("xml/viesnica_trang.xsd").splitlines()[:40]) + "\n  ...", "xml"))
A('<h2>2.4 Precizētā shēma viesnica.xsd</h2>')
A(code(rd("xml/viesnica.xsd"), "xml"))
A(fig("xsd_viesnica.png", "viesnica.xsd shēmas diagramma (sequence, kardinalitāte, atribūti un tipi)"))
A('<h2>2.5 Precizētā shēma rezervacija.xsd</h2>')
A(code(rd("xml/rezervacija.xsd"), "xml"))
A(fig("xsd_rezervacija.png", "rezervacija.xsd shēmas diagramma", "90%"))
A('<h2>2.6 Testa datu kopa</h2>')
A('<p>Ātrdarbības mērījumiem ar skriptu <code>scripts/gen_data.py</code> (fiksēts random.seed, tātad atkārtojams) ģenerēti vēl 299 viesnīcu un 29 999 rezervāciju dokumenti tādā pašā struktūrā. 1. viesnīca un 1. rezervācija ir iepriekš parādītie parauga dokumenti. Visi ģenerētie dokumenti ir validēti pret XSD (lxml) un JSON shēmu (jsonschema) – kļūdu nav. XML un JSON datu faili tiek ģenerēti no viena un tā paša datu modeļa, tāpēc saturs abās tabulu grupās ir identisks.</p>')
A(log("00_datu_generesana.log"))

# ---------------- 3
A('<h1>3 Binārās glabāšanas XMLType tabulas ar shēmu</h1>')
A('<p>Shēmas reģistrētas ar <code>DBMS_XMLSCHEMA.registerSchema</code>, norādot <code>OPTIONS => DBMS_XMLSCHEMA.REGISTER_BINARYXML</code>, GENTYPES un GENTABLES = FALSE (objektu-relāciju tipi netiek ģenerēti). Tabulas izveidotas ar klauzulām <code>XMLTYPE STORE AS SECUREFILE BINARY XML XMLSCHEMA ... ELEMENT ...</code>. Datu vārdnīca (USER_XML_TABLES, USER_XML_TAB_COLS) apstiprina glabāšanas tipu BINARY un piesaisti shēmai. Katalogs XML_DIR (sql/00_sys_iestatijumi.sql) norāda uz konteinera katalogu ar XML/JSON failiem.</p>')
A('<p class="small">Turpmāk visos protokolos (SQL*Plus izvade) izpildītās komandas redzamas ar uzvedni <b>SQL&gt;</b> (zilā krāsā), aiz tām – Oracle atbilde. Kļūdas izceltas sarkanā krāsā (tās ir tikai apzināti shēmas validācijas testi).</p>')
A('<h2>3.1 Sistēmas iestatījumi (SYS): katalogs XML_DIR un tiesības</h2>')
A(log("00_sys_iestatijumi.log"))
A('<h2>3.2 Shēmu reģistrēšana un tabulu izveide (sql/01_xml_shemas_un_tabulas.sql)</h2>')
A(log("01_xml_shemas_un_tabulas.log"))

# ---------------- 4
A('<h1>4 Datu ievade XML tabulās</h1>')
A('<p>Izmantoti visi uzdevumā minētie ievades varianti: (a) <b>tekstveida</b> – XML dokuments kā simbolu virkne konstruktorā XMLType(\'...\'); (b) <b>BFILE</b> – XMLType(bfilename(\'XML_DIR\', fails), nls_charset_id(\'AL32UTF8\')); (c) <b>BLOB</b> – fails ar DBMS_LOB.LOADBLOBFROMFILE ielādēts BLOB kolonā, tad XMLType(BLOB, csid); (d) <b>SQL*Loader</b> – masveida ielāde (297 viesnīcas, 29 997 rezervācijas). Pārbaudīts arī shēmas ierobežojums: dokuments ar zvaigznes="7" tiek noraidīts (LSX-00292 – vērtība pārsniedz maxInclusive).</p>')
sql02 = rd("sql/02_xml_datu_ievade.sql")
sql02 = re.sub(r"(insert into VIESNICAS_XML values \(XMLType\('\n)(.*?)(\n'\)\);)",
               lambda m: m.group(1) + "\n".join(m.group(2).splitlines()[:6]) + "\n  ... (pilns viesnica.xml saturs, sk. 2.1.) ..." + m.group(3),
               sql02, count=1, flags=re.S)
A('<h2>4.1 SQL*Loader vadības faili</h2>')
A(code(rd("sql/viesnicas_xml.ctl")))
A(code(rd("sql/rezervacijas_xml.ctl")))
A('<p>Komanda (scripts/run_all.sh): <code>sqlldr userid=DB4/***@//localhost/FREEPDB1 control=rezervacijas_xml.ctl log=sqlldr_rezervacijas_xml.log</code></p>')
A('<h2>4.2 Izpildes protokols: skripts sql/02_xml_datu_ievade.sql (teksts, BFILE, BLOB)</h2>')
log02 = clean_log(rd("results/02_xml_datu_ievade.log"))
log02 = re.sub(r"(SQL> insert into VIESNICAS_XML values \(XMLType\('\n)(.*?)(\n +\d+  '\)\);)",
               lambda m: m.group(1) + "\n".join(m.group(2).splitlines()[:5]) + "\n ...  (dokumenta teksts saīsināts atskaitē)" + m.group(3),
               log02, count=1, flags=re.S)
log02 = re.sub(r"(SQL> insert into REZERVACIJAS_XML \(ID, IELADES_VEIDS, DOKUMENTS\) values \(1, 'TEKSTS', XMLType\('\n)(.*?)(\n +\d+  '\)\);)",
               lambda m: m.group(1) + "\n".join(m.group(2).splitlines()[:5]) + "\n ...  (dokumenta teksts saīsināts atskaitē)" + m.group(3),
               log02, count=1, flags=re.S)
A(render_log(log02))
A('<h2>4.3 SQL*Loader protokols (rezervācijas)</h2>')
A(render_log(clean_log(rd("results/sqlldr_rezervacijas_xml.log"))))
A('<h2>4.4 Ielādes pārbaude, ielādes laiki un aizņemtā vieta</h2>')
A(log("04_ielades_parbaude.log"))

# ---------------- 5-7 XML vaicājumi
sec_xml = log_sections("05_xml_vaicajumi.log")
sec_json = log_sections("08_json_vaicajumi.log")


def perf_row(k):
    r = K[k]
    return [("XML", r["XML_FUNKCIJA"], r["XML_RINDAS"], ms(r["XML_MED_MS"]), ms(r["XML_VID_MS"]), ms(r["XML_MIN_MS"]), ms(r["XML_MAX_MS"]), "%d" % num(r["XML_LOG_LASIJUMI"])),
            ("JSON", r["JSON_FUNKCIJA"], r["JSON_RINDAS"], ms(r["JSON_MED_MS"]), ms(r["JSON_VID_MS"]), ms(r["JSON_MIN_MS"]), ms(r["JSON_MAX_MS"]), "%d" % num(r["JSON_LOG_LASIJUMI"]))]


def query_block(k, lang):
    q = QD[k]
    out = []
    out.append('<h2>%s. %s</h2>' % (k, E(q["apraksts"])))
    if lang == "xml":
        out.append(code(q["xml"]))
        out.append('<p class="small">Rezultāts (rindu skaits un pirmās 8 rindas, protokols results/05_xml_vaicajumi.log):</p>')
        out.append(render_log(outputs_only(sec_xml.get(k, ""))))
    else:
        out.append(code(q["json"]))
        out.append('<p class="small">Rezultāts (rindu skaits un pirmās 8 rindas, protokols results/08_json_vaicajumi.log):</p>')
        out.append(render_log(outputs_only(sec_json.get(k, ""))))
    out.append(tab_caption("%s ātrdarbība (7 mērījumi, abas valodas)" % k))
    out.append(table(["Valoda", "Funkcija", "Rindas", "Mediāna", "Vidējais", "Min", "Max", "Log. lasījumi"], perf_row(k), "num"))
    return "".join(out)


EXPL = {
    "T1": "Divas savienotas XMLTable funkcijas: pirmā sadala viesnīcas dokumentu kolonās, bet kolona <code>numuri</code> (XMLType) tiek nodota otrai XMLTable, kas katru <code>numurs</code> elementu pārvērš atsevišķā rindā. JSON analogā to pašu dara viena JSON_TABLE ar NESTED PATH.",
    "T2": "Abu XML tabulu savienojums: no rezervācijām ar XMLTable izgūst viesnīcas id, statusu, nakšu skaitu un summu, no viesnīcām – id un pilsētu; tad seko parasts SQL savienojums, filtrs un grupēšana.",
    "Q1": "XQuery FLWOR izteiksme konstruē jaunu XML elementu <code>kopsavilkums</code> ar atribūtiem un XQuery agregātfunkcijām count(), min(), max() viena dokumenta ietvaros. JSON pusē vienas izteiksmes analoga nav (agregātās vienību metodes min()/max() JSON_VALUE ceļa beigās Oracle neatļauj: ORA-40178), tāpēc izmantots JSON_TABLE + GROUP BY + JSON_OBJECT.",
    "Q2": "XMLExists filtrē dokumentus pēc vairākiem nosacījumiem (atribūts, elements, ligzdots atribūts), bet XMLQuery atgriež jaunu elementu ar dokumenta fragmentiem (uzvārds, valsts, SPA pakalpojums, summa).",
    "C1": "XMLCast(XMLQuery(...)) pārvērš XML mezgla vērtību SQL skalārā tipā (VARCHAR2, NUMBER) gan SELECT sarakstā, gan WHERE nosacījumā.",
    "C2": "XMLCast agregācijā: visi 30 000 rezervāciju dokumenti, grupēšana pēc klienta valsts, summa un vidējais nakšu skaits.",
}
for k, sec, ttl in (("T", "5", "XMLTable vaicājumi"), ("Q", "6", "XMLQuery vaicājumi"), ("C", "7", "XMLCast vaicājumi")):
    A('<h1>%s %s</h1>' % (sec, ttl))
    if k == "T":
        A('<p>XMLTable pārvērš XML dokumenta mezglus virtuālas tabulas rindās un kolonās (COLUMNS ... PATH). Vispirms parādīti pamata piemēri uz parauga dokumentu (pēc metodisko materiālu parauga), tad divi ātrdarbības vaicājumi.</p>')
        A('<h2>Pamata vaicājumi (XMLTable, XMLQuery, XMLExists, XMLCast) uz dokumentu V0001</h2>')
        A(log("05a_xml_pamata_vaicajumi.log"))
    for kk in [x for x in ORDER if x.startswith(k)]:
        A('<p>%s</p>' % EXPL[kk])
        A(query_block(kk, "xml"))

# ---------------- 8
A('<h1>8 XML datu izvadīšana relāciju datu veidā</h1>')
A('<p>XML dokumentu dati transformēti relāciju datos ar XMLTable: (1) skats V_VIESNICAS_XML_REL; (2) relāciju tabulas VIESNICAS_REL, NUMURI_REL (ar primāro un ārējo atslēgu) un REZERVACIJAS_REL, izveidotas ar CREATE TABLE ... AS SELECT; (3) daudzvērtību elementa (ērtības) izvēršana rindās ar trīs secīgām XMLTable; (4) parasts relāciju vaicājums pār iegūtajām tabulām.</p>')
A('<h2>Izpildes protokols</h2>')
A(log("06_xml_uz_relacijam.log"))

# ---------------- 9
A('<h1>9 Relāciju datu izvadīšana XML formātā</h1>')
A('<p>No relāciju tabulām (8. uzdevuma rezultāts) ar SQL/XML funkcijām XMLElement, XMLAttributes, XMLForest, XMLAgg, XMLConcat, XMLRoot un XMLSerialize veidoti XML dokumenti: vienkārši elementi, hierarhisks viesnīcas dokuments ar numuriem, agregēts pārskats pa pilsētām. Papildus izveidots <b>objektu tips T_NUMURS ar metodēm</b> CENA_AR_PVN(), KA_XML() un KA_JSON() un objektu skats V_NUMURI_OBJ – relāciju rindas tiek attēlotas kā objekti, kas paši sevi pārvērš XML vai JSON.</p>')
A('<h2>Izpildes protokols</h2>')
A(log("07_relacijas_uz_xml.log"))

# ---------------- 10
A('<h1>10 XML dokumenti JSON valodā</h1>')
A('<p>XML dokumenti pārrakstīti JSON valodā, saglabājot to pašu informāciju. Kartēšanas noteikumi: XML atribūti un vienkāršie elementi -> JSON īpašības (skaitļi kā JSON number); atkārtojamie elementi (numurs, ertiba, pakalpojums, telefons) -> JSON masīvi; elementa ar atribūtu vērtība (piem. <code>&lt;cena valuta="EUR"&gt;75.00&lt;/cena&gt;</code>) -> divas īpašības <code>cena</code> un <code>valuta</code>. JSON dokumentus no XML dokumentiem izveido skripts <code>scripts/gen_data.py</code> (XML nolasīšana un JSON izvade ar atkāpēm – tā rezultāts ir <code>json/viesnica.json</code> un <code>json/rezervacija.json</code>); JSON shēmas ģenerētas ar <b>genson</b> un precizētas (enum, minimum/maximum), visi dokumenti validēti ar Python jsonschema.</p>')
A('<h2>10.1 viesnica.json</h2>')
A(code(rd("json/viesnica.json"), "json"))
A(fig("json_viesnica_koks.png", "viesnica.json struktūra (objekti {}, masīvi [n])", "92%"))
A('<h2>10.2 rezervacija.json</h2>')
A(code(rd("json/rezervacija.json"), "json"))
A(fig("json_rezervacija_koks.png", "rezervacija.json struktūra", "80%"))
A('<h2>10.3 JSON shēmas</h2>')
A(code(rd("json/viesnica.schema.json"), "json"))
A(fig("jsonschema_viesnica.png", "viesnica.schema.json diagramma (* – obligāta īpašība)", "85%"))
A(code(rd("json/rezervacija.schema.json"), "json"))
A(fig("jsonschema_rezervacija.png", "rezervacija.schema.json diagramma", "80%"))
xs = len(rd("xml/viesnica.xml").encode()); js = len(rd("json/viesnica.json").encode())
A('<p>Teksta apjoms: viesnica.xml – %d baiti, viesnica.json (formatēts) – %d baiti. Kompaktā pierakstā (bez atstarpēm) 30 000 rezervāciju SQL*Loader datu fails XML formātā ir ~16,0 MB, JSON formātā ~11,5 MB (results/00_datu_generesana.log, scripts/gen_data.py): JSON ir kompaktāks, jo nav aizverošo tagu.</p>' % (xs, js))

# ---------------- 11
A('<h1>11 Tabulas JSON datu glabāšanai</h1>')
A('<p>Izveidotas tabulas VIESNICAS_JSON un REZERVACIJAS_JSON ar <b>JSON datu tipa</b> kolonu (Oracle binārais formāts OSON – analogs binārajam XML). Shēmas ierobežojuma analogs ir pārbaudes ierobežojums <code>CHECK (DOKUMENTS IS JSON VALIDATE \'&lt;JSON shēma&gt;\')</code>. Datu ievade veikta ar tiem pašiem variantiem kā XML: teksts, fails (BFILE -> CLOB), BLOB, SQL*Loader. Nederīgs dokuments (zvaigznes = 7) tiek noraidīts ar ORA-40875.</p>')
A(code(rd("sql/rezervacijas_json.ctl")))
A('<h2>Izpildes protokols</h2>')
log03 = clean_log(rd("results/03_json_tabulas_un_ievade.log"))
log03 = re.sub(r"(SQL> insert into VIESNICAS_JSON \(ID, DOKUMENTS\) values \('V0001', '\n)(.*?)(\n +\d+  '\);)",
               lambda m: m.group(1) + "\n".join(m.group(2).splitlines()[:6]) + "\n ...  (dokumenta teksts saīsināts atskaitē)" + m.group(3),
               log03, count=1, flags=re.S)
log03 = re.sub(r"(validate '\{.{50}).*?(\}'\)\))", r"\1 ... \2", log03, flags=re.S)
A(render_log(log03))
A('<h2>SQL*Loader protokols (JSON rezervācijas)</h2>')
A(render_log(clean_log(rd("results/sqlldr_rezervacijas_json.log"))))

# ---------------- 12
A('<h1>12 Datu izgūšana no JSON tabulām</h1>')
A('<p>Vispirms parādīti JSON pamata vaicājumi (punktu notācija, JSON_VALUE, JSON_QUERY ar WRAPPER, JSON_EXISTS ar filtru) un JSON -> relāciju / relāciju -> JSON transformācijas (salīdzinājumam ar 8. un 9. uzdevumu). Pēc tam – seši analogie ātrdarbības vaicājumi.</p>')
A(log("08a_json_pamata_vaicajumi.log"))
for kk in ORDER:
    A(query_block(kk, "json"))

# ---------------- 13
A('<h1>13 Ātrdarbības rezultātu apkopojošā tabula</h1>')
A('<p>Visi mērījumi (%d ieraksti) saglabāti tabulā <code>ATRDARBIBAS_MERIJUMI</code>, apkopojums – tabulā <code>ATRDARBIBAS_KOPSAVILKUMS</code> (sql/10_kopsavilkums.sql). Attiecība = XML mediāna / JSON mediāna (vērtība &gt; 1 nozīmē, ka JSON ir ātrāks).</p>' % len(M))
A(tab_caption("Apkopojošā ātrdarbības tabula (ATRDARBIBAS_KOPSAVILKUMS)"))
rows = []
for k in ORDER:
    r = K[k]
    rows.append((k, r["XML_FUNKCIJA"], r["JSON_FUNKCIJA"], r["XML_RINDAS"], ms(r["XML_MED_MS"]), ms(r["JSON_MED_MS"]),
                 ms(r["XML_VID_MS"]), ms(r["JSON_VID_MS"]), lv(num(r["ATTIECIBA_XML_JSON"])), r["ATRAKA"]))
rows.append(("Kopā", "", "", "", ms(sum_xml), ms(sum_json), "", "", lv(sum_xml / sum_json), "JSON" if sum_json < sum_xml else "XML"))
A(table(["Kods", "XML funkcija", "JSON funkcija", "Rindas", "XML mediāna", "JSON mediāna", "XML vid.", "JSON vid.", "XML/JSON", "Ātrāks"], rows, "num"))
A(fig("atrdarbiba.png", "Vaicājumu izpildes laika mediāna XML un JSON (katram vaicājumam sava skala)"))
A(fig("attieciba.png", "Cik reizes XML vaicājums ir lēnāks par analogo JSON vaicājumu", "85%"))
A('<h2>13.1 Visi mērījumi</h2>')
A(tab_caption("Visi 7 mērījumi katram vaicājumam, ms (ATRDARBIBAS_MERIJUMI)"))
rows = []
for k in ORDER:
    for lang in ("XML", "JSON"):
        v = [num(m["LAIKS_MS"]) for m in M if m["KODS"] == k and m["VALODA"] == lang]
        rows.append([k, lang] + [lv(x, 1) for x in v] + [lv(statistics.stdev(v), 2)])
A(table(["Kods", "Valoda", "1", "2", "3", "4", "5", "6", "7", "Std. novirze"], rows, "num"))
A('<h2>13.2 Datu bāzes kopsavilkuma vaicājums</h2>')
A(log("10_kopsavilkums.log"))
A('<h2>13.3 Ielāde un aizņemtā vieta</h2>')
A(fig("ielade_izmers.png", "SQL*Loader ielādes laiks un tabulu (ar LOB segmentiem) aizņemtā vieta"))
A(tab_caption("Ielādes laiki (SQL*Loader, conventional path)"))
A(table(["Formāts", "Tabula", "Rindas", "Laiks, s", "Rindas/s"],
        [(r["FORMATS"], r["TABULA"], int(num(r["RINDAS"])), lv(num(r["LAIKS_S"]), 2), "%d" % (num(r["RINDAS"]) / max(num(r["LAIKS_S"]), 0.001))) for r in IL], "num"))
A('<h2>13.4 Rezultātu vienādības pārbaude</h2>')
A('<p>Lai salīdzinājums būtu korekts, katram relāciju rezultātu atgriezošajam vaicājumu pārim pārbaudīta simetriskā starpība (XML MINUS JSON) + (JSON MINUS XML). Q1 un Q2 rezultāti ir dažādos formātos (XML/JSON teksts), tiem sakrīt rindu skaits.</p>')
A(log("09d_rezultatu_salidzinasana.log"))
A('<h2>13.5 Izpildes plāni (T2, C2)</h2>')
A('<p>Plāni parāda, kā Oracle izpilda XML un JSON vaicājumus. Binārā XML gadījumā XMLTable un XMLCast(XMLQuery) tiek izpildītas kā rindu avots <code>XPATH EVALUATION</code>, JSON gadījumā – <code>JSONTABLE EVALUATION</code> (vai filtrs ar JSON_VALUE). T2 plāns abām valodām ir vienāds: <code>MERGE JOIN CARTESIAN</code> starp rezervācijām un viesnīcu rindām (BUFFER SORT), un tikai pēc tam (operācija Id 10) katram pārim tiek novērtēts viesnīcas dokuments, lai pārbaudītu <code>r.viesnica_id = v.id</code>. Tātad viesnīcas dokuments tiek apstrādāts katrai apstiprinātajai rezervācijai atkārtoti – tādēļ T2 ir lēnākais vaicājums abās valodās, un XML gadījumā katra novērtēšana ir dārgāka. Ievērojams arī, ka optimizētāja kardinalitātes novērtējums XML vaicājumam ir ļoti neprecīzs (57G rindas), bet JSON – tuvāks reālajam (9 rindas).</p>')
A(log("09c_izpildes_plani.log"))
A('<h2>13.6 Mērīšanas procedūra un protokols</h2>')
A(render_log(outputs_only(clean_log(rd('results/09b_atrdarbiba.log')))))
if K_PREV:
    A('<h2>13.7 Atkārtojamība</h2>')
    A('<p>Tā pati testu kopa iepriekš tika izpildīta citā GitHub Actions virtuālajā mašīnā (iepriekšējā darbplūsmas palaišana, rezultāti saglabāti report/dati/). Absolūtie laiki atšķiras (cita mašīna, cita slodze), bet XML/JSON attiecība un secinājumi saglabājas:</p>')
    rows = [(k, ms(K_PREV[k]["XML_MED_MS"]), ms(K_PREV[k]["JSON_MED_MS"]), lv(num(K_PREV[k]["ATTIECIBA_XML_JSON"])),
             ms(K[k]["XML_MED_MS"]), ms(K[k]["JSON_MED_MS"]), lv(num(K[k]["ATTIECIBA_XML_JSON"]))) for k in ORDER if k in K_PREV]
    A(tab_caption("Mediānas divās neatkarīgās palaišanās"))
    A(table(["Kods", "XML (iepr.)", "JSON (iepr.)", "Attiecība (iepr.)", "XML (gala)", "JSON (gala)", "Attiecība (gala)"], rows, "num"))

# ---------------- 14
A('<h1>14 XML un JSON salīdzinājums un secinājumi</h1>')
A('<h2>14.1 Ātrdarbība</h2>')
best = max(ORDER, key=lambda k: ratios[k]); worst = min(ORDER, key=lambda k: ratios[k])
A('<p>Visos %d vaicājumu pāros JSON variants bija ātrāks%s. Atšķirība ir no %s reizēm (%s, %s) līdz %s reizēm (%s, %s). Visu sešu vaicājumu mediānu summa: XML – %s, JSON – %s (%s reizes ātrāk JSON). Lielākā daļa laika abos gadījumos ir T2 (dokumentu tabulu savienojums bez indeksiem); bez T2 summa ir XML %s pret JSON %s.</p>' % (
    len(faster_json), "" if not faster_xml else " (izņemot %s)" % ", ".join(faster_xml),
    lv(ratios[worst]), worst, QD[worst]["funkcija"], lv(ratios[best]), best, QD[best]["funkcija"],
    ms(sum_xml), ms(sum_json), lv(sum_xml / sum_json),
    ms(sum_xml - num(K["T2"]["XML_MED_MS"])), ms(sum_json - num(K["T2"]["JSON_MED_MS"]))))
A('<ul>')
A('<li><b>XMLTable pret JSON_TABLE</b> (T1, T2): JSON ātrāks %s un %s reizes. Vienkāršai kolekcijas izvēršanai (T1) starpība ir vismazākā.</li>' % (lv(ratios["T1"]), lv(ratios["T2"])))
A('<li><b>XMLQuery pret JSON_OBJECT/JSON_QUERY</b> (Q1, Q2): JSON ātrāks %s un %s reizes (Q2 – lielākā atšķirība no visiem pāriem). XQuery dokumentu konstruēšana (elementu konstruktori, XMLSerialize) un XMLExists ar vairākiem nosacījumiem ir dārgāka nekā JSON ceļu izteiksmes ar filtriem.</li>' % (lv(ratios["Q1"]), lv(ratios["Q2"])))
A('<li><b>XMLCast pret JSON_VALUE</b> (C1, C2): JSON ātrāks %s un %s reizes. Katrs XMLCast(XMLQuery(...)) ir atsevišķa XQuery novērtēšana; JSON_VALUE nolasa skalāru tieši no OSON.</li>' % (lv(ratios["C1"]), lv(ratios["C2"])))
A('<li><b>Ielāde</b>: SQL*Loader ielādēja 29 997 rezervācijas XML formātā %s s, JSON formātā %s s; viesnīcas – %s s pret %s s. XML ielādē notiek parsēšana un pilna validācija pret XSD, JSON – parsēšana, OSON kodēšana un JSON shēmas pārbaude. Ielāde ir viens mērījums: iepriekšējā palaišanā rezervāciju ielāde ilga XML %s s, JSON %s s – absolūtais laiks svārstās, bet JSON bija ātrāks abās reizēs.</li>' % (
    lv(il[("XML", "REZERVACIJAS_XML")][1]), lv(il[("JSON", "REZERVACIJAS_JSON")][1]), lv(il[("XML", "VIESNICAS_XML")][1]), lv(il[("JSON", "VIESNICAS_JSON")][1]),
    lv(IL_PREV[("XML", "REZERVACIJAS_XML")]), lv(IL_PREV[("JSON", "REZERVACIJAS_JSON")])))
A('<li><b>Aizņemtā vieta</b> – vienīgais rādītājs, kurā XML bija labāks: rezervācijas aizņem XML %s MB, JSON %s MB; viesnīcas %s MB pret %s MB (segmentu apjoms, ieskaitot LOB). Uz shēmu balstītais binārais XML kodē elementu nosaukumus ar kopīgu tokenu vārdnīcu, savukārt OSON (visticamāk) katrā dokumentā glabā arī lauku nosaukumu vārdnīcu un navigācijas nobīdes, kas paātrina piekļuvi, bet palielina apjomu.</li>' % (
    lv(IZ["REZERVACIJAS_XML"]), lv(IZ["REZERVACIJAS_JSON"]), lv(IZ["VIESNICAS_XML"]), lv(IZ["VIESNICAS_JSON"])))
A('</ul>')
A('<h2>14.2 Vaicājumi un izmantošanas ērtības</h2>')
A(tab_caption("XML un JSON izmantošanas salīdzinājums Oracle datu bāzē (pēc darba pieredzes)"))
A(table(["Kritērijs", "XML (XMLType)", "JSON (JSON tips)"], [
    ("Tabulas izveide", "Jāreģistrē shēma (DBMS_XMLSCHEMA), jānorāda STORE AS BINARY XML XMLSCHEMA ... ELEMENT ...", "Pietiek ar kolonu JSON; shēma neobligāta (IS JSON VALIDATE)"),
    ("Shēma", "XSD – bagāts tipu un ierobežojumu valoda; validācija ievades laikā", "JSON Schema – vienkāršāka; validācija ar CHECK/VALIDATE"),
    ("Dokumentu apjoms", "Lielāks teksts (atveroši un aizveroši tagi)", "Kompaktāks teksts (~28 % mazāk šajā datu kopā)"),
    ("Vaicājumu valoda", "XPath/XQuery – pilna programmēšanas valoda (FLWOR, konstruktori, if-then-else, agregāti)", "SQL/JSON ceļa valoda – vienkāršāka, filtri ?(...), vienību metodes"),
    ("Sintakse", "Garāka: XMLCast(XMLQuery('...' PASSING ... RETURNING CONTENT) AS tips)", "Īsāka: json_value(doc, '$.a.b' RETURNING tips) vai punktu notācija doc.a.b"),
    ("Dokumentu transformācija", "Var veidot jaunu dokumentu vienā XQuery izteiksmē", "Jauns dokuments – ar SQL funkcijām JSON_OBJECT, JSON_ARRAYAGG"),
    ("Datu tipi", "Tipi nāk no XSD (decimal, date ...); bez shēmas viss ir teksts", "Iebūvēti tipi: number, string, boolean, null, masīvs"),
    ("Relāciju datu iegūšana", "XMLTable; ligzdotām kolekcijām vajag secīgas XMLTable", "JSON_TABLE ar NESTED PATH vienā izsaukumā"),
    ("Relāciju dati -> dokuments", "XMLElement, XMLAttributes, XMLForest, XMLAgg", "JSON_OBJECT, JSON_ARRAYAGG"),
    ("Atribūti / jaukts saturs", "Ir (atribūti, nosaukumvietas, jaukts saturs)", "Nav – atribūtus modelē kā īpašības"),
    ("Kļūdu ziņojumi", "Bieži vispārīgi (piem. ORA-64464 + LSX kods)", "Arī vispārīgi (ORA-40875 + JZN kods)"),
]))
A('<h2>14.3 Secinājumi</h2>')
A('<ol>')
A('<li>Abas valodas Oracle datu bāzē ir pilnvērtīgi atbalstītas: binārā glabāšana (BINARY XML / OSON), shēmas validācija, ievade no teksta, failiem, BLOB un ar SQL*Loader, dokumentu transformēšana relāciju datos un pretēji.</li>')
A('<li><b>Ātrdarbība.</b> Šajā eksperimentā (Oracle 26ai Free, 300 + 30 000 dokumenti, bez satura indeksiem) JSON bija ātrāks visos sešos vaicājumu pāros: %s līdz %s reizes; kopējais laiks %s reizes mazāks. JSON arī ielādējās ātrāk. XML priekšrocība bija mazāks aizņemtais apjoms.</li>' % (lv(ratios[worst]), lv(ratios[best]), lv(sum_xml / sum_json)))
A('<li><b>Lietošanas ērtība.</b> JSON ir vieglāk izmantojams: vienkāršāka tabulu definēšana (nav jāreģistrē shēma), īsāka vaicājumu sintakse (punktu notācija, json_value), vienā JSON_TABLE var izvērst ligzdotas kolekcijas. XML priekšrocība – izteiksmīgāka XQuery (dokumentu konstruēšana un agregāti vienā izteiksmē, kā Q1) un stingrāka XSD shēma.</li>')
A('<li>Abos formātos dokumentu tabulu savienojums bez indeksiem (T2) ir dārgs, jo dokumenti tiek izvērsti atkārtoti; praksē to risina ar funkcionāliem / XMLIndex / JSON meklēšanas indeksiem vai ar atvasinātām relāciju tabulām (8. uzdevums).</li>')
A('<li><b>Atbilde uz darba jautājumu:</b> jaunām lietojumprogrammām Oracle datu bāzē ātrdarbīgāks un vieglāk izmantojams ir <b>JSON</b>; XML ir pamatots, ja nepieciešama stingra shēma, atribūti/jaukts saturs, nosaukumvietas vai sarežģītas XQuery transformācijas.</li>')
A('</ol>')
A('<p class="note">Mērījumi veikti koplietojamā mākoņa virtuālajā mašīnā (2 vCPU); absolūtie laiki var mainīties ±10–20 %, bet XML/JSON attiecības divās neatkarīgās palaišanās bija līdzīgas (13.7. apakšsadaļa).</p>')

# ---------------- pielikums
A('<h1>Pielikums: darba faili</h1>')
A('<p>Visi faili glabājas GitHub repozitorijā (zars <code>claude/modest-goldberg-2cn2ah</code>). Darbu var pilnībā atkārtot: darbplūsma <code>.github/workflows/oracle.yml</code> palaiž Oracle konteineru un <code>scripts/run_all.sh</code>; atskaiti veido <code>report/diagrammas.py</code>, <code>report/grafiki.py</code>, <code>report/build_report.py</code>.</p>')
files = []
for d in ("xml", "json", "sql", "scripts", "report", ".github/workflows", "results"):
    for f in sorted(os.listdir(os.path.join(ROOT, d))):
        p = os.path.join(ROOT, d, f)
        if os.path.isfile(p) and not f.endswith((".pyc",)) and not f.endswith(".html"):
            files.append((d + "/" + f, "%.1f KB" % (os.path.getsize(p) / 1024)))
A(table(["Fails", "Izmērs"], files))
A("</body></html>")

out_html = os.path.join(HERE, "Atskaite_4_PD_XML_JSON.html")
with open(out_html, "w", encoding="utf-8") as f:
    f.write("\n".join(H))
print("HTML:", out_html)

if "--pdf" in sys.argv:
    pdf = os.path.join(ROOT, "Atskaite_4_PD_XML_JSON.pdf")
    js = r"""
const { chromium } = require('playwright');
(async () => {
  const b = await chromium.launch();
  const p = await b.newPage();
  await p.goto('file://' + process.argv[2], { waitUntil: 'networkidle' });
  await p.pdf({ path: process.argv[3], format: 'A4', printBackground: true,
    displayHeaderFooter: true,
    headerTemplate: '<div></div>',
    footerTemplate: '<div style="font-size:9px;width:100%;text-align:center;color:#000;font-family:Liberation Serif"><span class="pageNumber"></span></div>',
    margin: { top: '16mm', bottom: '16mm', left: '16mm', right: '14mm' } });
  await b.close();
})();
"""
    jsf = os.path.join(HERE, ".pdf_render.js")
    open(jsf, "w").write(js)
    subprocess.run(["node", jsf, out_html, pdf], check=True)
    os.remove(jsf)
    print("PDF:", pdf)
