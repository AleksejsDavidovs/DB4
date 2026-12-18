#!/usr/bin/env python3
"""Drauga 4. praktiskā darba atskaite DOCX formātā.

Teksts pārņemts no viņa PDF atskaites (ar labojumiem, sk. ../LABOJUMI.md), SQL kods un pielikumi -
tieši no skriptu failiem ../sql, dokumenti - no ../dokumenti, otrās vides rezultāti - no ../rezultati.
Izmantošana: python3 build_docx.py <ref.docx> [lappušu_numuri.json]
"""
import html, json, os, re, subprocess, sys

HERE = os.path.dirname(os.path.abspath(__file__))
D = os.path.join(HERE, "..")
REF = sys.argv[1]
PAGES = json.load(open(sys.argv[2])) if len(sys.argv) > 2 else {}
OUT_HTML = os.path.join(HERE, "atskaite.html")
OUT = os.path.join(D, "DB4_praktiskais_darbs_Devids_Geks.docx")


def rd(*p):
    return open(os.path.join(D, *p), encoding="utf-8").read()


def e(s):
    return html.escape(s, quote=False)


def code(s):
    return "<pre><code>%s</code></pre>\n" % e(s.strip("\n"))


def block(fname, tag):
    """SQL fragments no faila: no rindas '-- [tag]' līdz nākamajam '-- [' vai faila beigām."""
    t = rd("sql", fname)
    i = t.index("-- [%s]" % tag)
    j = t.find("\n-- [", i + 1)
    return t[i:] if j < 0 else t[i:j]


def lines(fname, a, b):
    return "".join(rd("sql", fname).splitlines(True)[a - 1:b])


H = []
def h1(t): H.append("<h1>%s</h1>\n" % e(t))
def h2(t): H.append("<h2>%s</h2>\n" % e(t))
def p(t): H.append("<p>%s</p>\n" % t)
def cap(t): H.append('<p>CAPTION:%s</p>\n' % e(t))
def img(path, alt): H.append('<p><img src="%s" alt="%s" /></p>\n' % (path, e(alt)))
def c(s): H.append(code(s))


def table(head, rows, widths=None):
    s = "<table>\n<thead><tr>%s</tr></thead>\n<tbody>\n" % "".join("<th>%s</th>" % x for x in head)
    for r in rows:
        s += "<tr>%s</tr>\n" % "".join("<td>%s</td>" % x for x in r)
    H.append(s + "</tbody>\n</table>\n")


def ol(items):
    H.append("<ol>\n%s</ol>\n" % "".join("<li>%s</li>\n" % x for x in items))


def ul(items):
    H.append("<ul>\n%s</ul>\n" % "".join("<li>%s</li>\n" % x for x in items))


# ------------------------------------------------------------------ titullapa un saturs
H.append("<p>TITLE_PAGE</p>\n")
SATURS = [
    "1. Darba uzdevums", "2. Ievads un darba vide", "3. Tabulu projektēšana XML dokumentu glabāšanai",
    "4. XML dokumenti, redaktors un shēmas", "5. Shēmu reģistrēšana un binārās XMLType tabulas",
    "6. Datu ievade XML tabulās", "7. XMLTable vaicājumi", "8. XMLQuery vaicājumi", "9. XMLCast vaicājumi",
    "10. XML datu izvadīšana relāciju datu veidā", "11. Relāciju datu izvadīšana XML formātā",
    "12. XML dokumenti JSON valodā", "13. JSON tabulas un datu ievade", "14. Datu izgūšana no JSON tabulām",
    "15. Ātrdarbības rezultātu apkopojošā tabula", "16. Papildu eksperimenti",
    "17. XML un JSON lietošanas salīdzinājums", "18. Secinājumi", "Pielikumi"]
H.append("<p>SATURS_HEADING</p>\n")
for s in SATURS:
    H.append("<p>TOC:%s\t%s</p>\n" % (e(s), PAGES.get(s, "")))
H.append("<p>PAGEBREAK</p>\n")

# ------------------------------------------------------------------ 1
h1("1. Darba uzdevums")
p("Ceturtais praktiskais darbs. Nestrukturētu un daļēji strukturētu datu glabāšanas datu bāzē iespēju izpēte.")
p("Darba mērķis ir noskaidrot kura no datu bāzēm XML vai JSON ir ātrdarbīgāka un vieglāk izmantojama.")
ol(["Jāizprojektē divas tabulas ar XML dokumentu glabāšanu.",
    "Ar izvēlētu XML redaktoru jāizveido izprojektētie XML dokumenta vai dokumentu faili (grafiskais attēlojums jāiekļauj darbā). Tiem jānoģenerē atbilstošie shēmu faili.",
    "Binārās glabāšanas XMLType tipa tabulu ar shēmas izmantošanu definēšana. Tagad šis XML datu glabāšanas veids ir galvenais (sākot ar Oracle 11.2 versiju).",
    "Datu ievade izveidotajās tabulās (varianti: tekstveida, lielo objektu BLOB un SQL*Loader izmantošana).",
    "XMLTable vaicājumu izpilde (2 vaicājumi). Ātrdarbības rezultātu ieguve.",
    "XMLQuery vaicājumu izpilde (2 vaicājumi). Ātrdarbības rezultātu ieguve.",
    "XMLCast vaicājumu izpilde (2 vaicājumi). Ātrdarbības rezultātu ieguve.",
    "XML datu izvadīšana relāciju datu veidā (XML dokumenta datu transformēšana relāciju datos).",
    "Relāciju datu izvadīšana XML datu formātā (relāciju datu transformēšana XML datu formātā).",
    "XML dokumentus pārrakstīt JSON valodā. Izmantot kādu JSON redaktoru.",
    "Tabulu izveidošana JSON datu glabāšanai (tabulas definēšana, datu ievade).",
    "Datu izgūšana no tabulas ar JSON datu glabāšanu. Izmantot analogus vaicājumus kā XML gadījumā.",
    "Ātrdarbības rezultātus ierakstīt apkopojošā tabulā.",
    "XML un JSON valodas lietošanas datu bāzē salīdzinājums (vaicājumi un izmantošanas ērtības)."])

# ------------------------------------------------------------------ 2
h1("2. Ievads un darba vide")
p("Darbā salīdzinu divus daļēji strukturētu datu formātus Oracle datu bāzē – XML (XMLType ar bināro glabāšanu un XSD shēmu) un JSON (JSON datu tips, kas glabājas binārajā formātā OSON). Lai salīdzinājums būtu godīgs, abos formātos ievadīju tieši tos pašus datus un katram XML vaicājumam uzrakstīju JSON vaicājumu, kas atgriež to pašu rezultātu. Tad var salīdzināt divas lietas, kas prasītas darba mērķī: (1) cik ātri tiek izpildīti analogi vaicājumi un datu ievade un (2) cik ērti ir uzrakstīt vaicājumus, definēt tabulas un pārbaudīt datus.")
p("<b>Tēma – interneta veikals.</b> Izvēlējos to tāpēc, ka tajā ir divi dabiski dokumentu veidi: produkts (katalogs ar noliktavas atlikumiem un īpašībām) un pasūtījums (klients, piegāde un pasūtījuma rindu saraksts). Abos dokumentos ir ligzdoti saraksti, tāpēc vaicājumos jāizvērš dokumenta iekšējās daļas – tieši tās operācijas, ko XML un JSON funkcijas dara atšķirīgi.")
p("<b>Ko sagaidu.</b> JSON ir vienkāršāka valoda (nav atribūtu, nosaukumvietu, elementu secības), un Oracle 23ai/26ai JSON tipam ir īpaši optimizēts binārais formāts, tāpēc sagaidu, ka JSON vaicājumi būs ātrāki un īsāki. No XML sagaidu stingrāku datu pārbaudi (XSD shēma) un spēcīgāku vaicājumu valodu (XQuery).")
table(["Komponents", "Vērtība"], [
    ["DBVS", "Oracle AI Database 26ai EE (Release 23.26), Oracle FreeSQL tiešsaistes vide (freesql.com)"],
    ["Klients", "FreeSQL SQL Worksheet (Script Output, DBMS Output, Explain Plan)"],
    ["XML rīki", "Code Beautify XML Viewer (koka skats), FreeFormatter XSD Generator, xmllint (shēmas pārbaude)"],
    ["JSON rīki", "Code Beautify JSON Viewer (koka skats), genson (JSON shēmas ģenerēšana), Python jsonschema (pārbaude)"],
    ["Datu apjoms", "300 produktu un 5000 pasūtījumu dokumentu katrā formātā (pasūtījumos 15 002 rindas)"],
    ["Laika mērīšana", "PL/SQL pakete MERIJUMI: DBMS_SQL parse + execute + visu rindu nolasīšana, laiks ar SYSTIMESTAMP"],
    ["Otrā vide (SQL*Loader, protokoli)", "Oracle AI Database 26ai Free Release 23.26.4 Docker konteinerā (GitHub Actions, 4 vCPU AMD EPYC 9V45), SQL*Plus, SQL*Loader"]])
p("<b>Mērīšanas kārtība.</b> Katru vaicājumu vispirms izpildīju vienu reizi ar jaunu SQL tekstu (pirmā izpilde ar parsēšanu un plāna veidošanu), tad vēl 5 reizes, pamīšus XML un JSON variantu (T1, JT1, T2, JT2, …). Salīdzinājumā izmantoju 5 izpilžu vidējo laiku. Visām rezultāta rindām procedūra aprēķina kontrolsummu (jaucējvērtību summu) – ja XML un JSON variantam sakrīt rindu skaits un kontrolsumma, rezultāti ir vienādi. FreeSQL ir koplietota vide, tāpēc absolūtie laiki ir orientējoši. Pēc pirmajām divām izpildēm laiki nostabilizējās (atšķirības dažu procentu robežās), un XML/JSON attiecība visos atkārtojumos bija tāda pati (visi atsevišķie mērījumi otrajā vidē – 15.3. tabulā).")
p("<b>Vides ierobežojumi.</b> Lietotāja kvota ir 10 MB, tāpēc datu apjoms ir 5000 pasūtījumu. FreeSQL nav piekļuves serverim un operētājsistēmai, tāpēc tur nevarēja izmantot SQL*Loader un V$ skatus (loģiskos lasījumus).")
p("<b>Otrā vide.</b> Lai izpildītu arī SQL*Loader variantu un saglabātu pilnus izpildes protokolus, visus skriptus (bez izmaiņām) izpildīju vēl otrā vidē – Oracle AI Database 26ai Free (Release 23.26.4) Docker konteinerā GitHub Actions virtuālajā mašīnā. Šajā vidē ir pieejama komandrinda un failu sistēma, tāpēc tur izpildīju SQL*Loader ievadi (6.4. nod.) un pārbaudīju 15. nodaļas rezultātu atkārtojamību (15.2. nod.). Absolūtie laiki abās vidēs atšķiras, tāpēc tie nav jaukti vienā tabulā. Papildu skripti otrajai videi – H pielikumā.")

# ------------------------------------------------------------------ 3
h1("3. Tabulu projektēšana XML dokumentu glabāšanai")
p("Izmantoju divus XML glabāšanas veidus, kas apskatīti lekcijās:")
ul(["<b>PRODUKTI_XML</b> – XMLType objektu tabula: katra rinda ir viens XML dokuments, tabulai nav citu kolonu (dokumentam piekļūst ar pseidokolonu OBJECT_VALUE). Der katalogam, kur viss par produktu ir dokumentā.",
    "<b>PASUTIJUMI_XML</b> – relāciju tabula ar XMLType kolonu DOK un parastām kolonām ID (primārā atslēga) un IEVADE (ievades veids). Der, ja blakus dokumentam vajag relāciju atslēgu vai metadatus."])
p("Abas tabulas glabā dokumentus binārā XML formātā un ir piesaistītas reģistrētai XSD shēmai (5. nod.). JSON tabulas (13. nod.) izveidoju ar tādu pašu struktūru, bet ar JSON kolonu. Starptabula DOK_FAILI vajadzīga BLOB ievades variantam, tabulas PASUTIJUMI_REL un RINDAS_REL ir 8. uzdevuma rezultāts.")
img(os.path.join(D, "img", "tabulas.png"), "tabulas")
cap("1. attēls. Darbā izveidotās tabulas")

# ------------------------------------------------------------------ 4
h1("4. XML dokumenti, redaktors un shēmas")
p("Abu dokumentu struktūru izprojektēju tā, lai tajā būtu gan elementi, gan atribūti un atkārtojami ligzdoti elementi. Kā redaktoru izmantoju <b>Code Beautify XML Viewer</b> – tajā kreisajā pusē ir teksta redaktors, labajā – dokumenta koka (grafiskais) attēlojums, kurā elementi parādīti oranžā krāsā, bet atribūti ar „@” zīmi.")
IM = os.path.join(HERE, "img")
img(os.path.join(IM, "i-000.png"), "xml1"); cap("2. attēls. Produkta dokuments produkts_P0007.xml un tā koka attēlojums XML redaktorā")
img(os.path.join(IM, "i-001.png"), "xml2"); cap("3. attēls. Pasūtījuma dokuments pasutijums_100001.xml un tā koka attēlojums")
p("Produkta dokuments (atribūti kods un aktivs; noliktavā katram veikalam savs elements atlikums, īpašību saraksts):")
c(rd("dokumenti", "produkts_P0007.xml"))
p("Pasūtījuma dokuments (klients, piegāde un pasūtījuma rindas; rindas dati glabājas atribūtos, jo tie ir īsi un vienkārši):")
c(rd("dokumenti", "pasutijums_100001.xml"))
p("<b>Shēmu ģenerēšana.</b> XSD shēmas noģenerēju ar <b>FreeFormatter XSD Generator</b> (dizains „Russian Doll” – viss ligzdots vienā elementā). Ģenerators no parauga dokumenta pareizi atpazina struktūru un tipus (xs:date, xs:decimal), bet tas neko nezina par pieļaujamām vērtībām. Tāpēc ģenerētās shēmas papildināju: statusam un piegādes veidam pievienoju uzskaitījumus (xs:enumeration), daudzumam – tipu xs:positiveInteger, īpašībām – minOccurs=\"0\". Abus dokumentus pārbaudīju pret shēmām ar xmllint (rezultāts „validates”). Pilnas shēmas ir A pielikumā.")
img(os.path.join(IM, "i-002.png"), "xsd"); cap("4. attēls. Pasūtījuma XSD shēmas ģenerēšana no parauga dokumenta")
p("Papildinātās pasūtījuma shēmas būtiskākā daļa (uzskaitījums statusam):")
c('''<xs:attribute name="statuss" use="required">
  <xs:simpleType>
    <xs:restriction base="xs:string">
      <xs:enumeration value="jauns"/>      <xs:enumeration value="apmaksāts"/>
      <xs:enumeration value="nosūtīts"/>   <xs:enumeration value="piegādāts"/>
      <xs:enumeration value="atcelts"/>
    </xs:restriction>
  </xs:simpleType>
</xs:attribute>''')

# ------------------------------------------------------------------ 5
h1("5. Shēmu reģistrēšana un binārās XMLType tabulas")
p("Lai tabulu varētu piesaistīt shēmai, shēma vispirms jāreģistrē datu bāzē ar DBMS_XMLSCHEMA.registerSchema. Svarīgākie parametri:")
ul(["<b>local =&gt; true</b> – shēma redzama tikai manā lietotāja shēmā;",
    "<b>gentypes =&gt; false, gentables =&gt; false</b> – netiek veidoti objektu tipi un tabulas, jo tie vajadzīgi tikai vecajam objektu-relāciju glabāšanas veidam;",
    "<b>options =&gt; dbms_xmlschema.REGISTER_BINARYXML</b> – shēma tiek reģistrēta binārajai XML glabāšanai."])
c('''begin
  dbms_xmlschema.registerSchema(
     schemaurl => 'produkts.xsd',
     schemadoc => q'~ ... produkts.xsd saturs ... ~',
     local => true, gentypes => false, gentables => false,
     options => dbms_xmlschema.REGISTER_BINARYXML);
  -- tāpat pasutijums.xsd
end;
/
select schema_url, local, binary from user_xml_schemas;

SCHEMA_URL       LOCAL BINARY
---------------- ------ ------
produkts.xsd     YES    YES
pasutijums.xsd   YES    YES''')
p("Tabulas definīcijā <b>XMLTYPE STORE AS BINARY XML</b> norāda bināro glabāšanu (dokuments tiek parsēts vienreiz ievades brīdī un glabājas kompaktā, iepriekš apstrādātā formā LOB segmentā), bet <b>XMLSCHEMA \"…\" ELEMENT \"…\"</b> – shēmu un saknes elementu. Ar shēmu Oracle ievadot pārbauda dokumentu (6.3. nod.) un var glabāt vērtības to īstajos tipos, nevis kā tekstu.")
c(lines("02_tabulas.sql", 3, 17))

# ------------------------------------------------------------------ 6
h1("6. Datu ievade XML tabulās")
p("Lai abos formātos būtu vienādi dati, uzrakstīju PL/SQL paketi DATI (C pielikums). Tās funkcijas PRODUKTS_XML(i) un PRODUKTS_JSON(i) atgriež viena un tā paša produkta dokumentu XML vai JSON tekstā – abos gadījumos gadījuma skaitļu ģenerators tiek inicializēts ar dokumenta numuru (dbms_random.seed(i)), tāpēc saturs sakrīt. Tāpat ir funkcijas pasūtījumiem. Produkta cena ir deterministiska funkcija no produkta numura, lai pasūtījuma rindās būtu īstās cenas.")
h2("6.1. Ievade no BLOB (produkti)")
p("Šis variants atbilst situācijai, kad XML fails ir ielādēts datu bāzē kā binārs lielais objekts (piemēram, augšupielādēts no lietotnes). Katru produkta dokumentu pārvērtu baitos (UTF-8) un ievietoju starptabulā DOK_FAILI kā BLOB, tad no BLOB izveidoju XMLType, norādot rakstzīmju kopu:")
c('''for i in 1 .. 300 loop
  insert into DOK_FAILI values ('produkts_P' || lpad(i, 4, '0') || '.xml',
                                utl_i18n.string_to_raw(DATI.PRODUKTS_XML(i), 'AL32UTF8'));
end loop;
insert into PRODUKTI_XML
select XMLType(SATURS, nls_charset_id('AL32UTF8')) from DOK_FAILI;   -- 300 rindas, 237 ms''')
h2("6.2. Teksta ievade (pasūtījumi)")
p("Pasūtījumus ievadīju no teksta (CLOB) ar XMLType konstruktoru. Lai ievades laikā neieskaitītu dokumentu ģenerēšanu, vispirms atsevišķi izmērīju, cik ilgi aizņem tikai 5000 dokumentu ģenerēšana (1201 ms), un to atņēmu.")
c('''for i in 1 .. 5000 loop
  insert into PASUTIJUMI_XML values (i, 'teksts', XMLType(DATI.PASUTIJUMS_XML(i)));
end loop;
commit;                                   -- 3464 ms, no tā ģenerēšana 1201 ms''')
p("Tekstveida ievadi var izdarīt arī tieši ar dokumenta literāli (insert … values (…, XMLType('&lt;pasutijums …&gt;…&lt;/pasutijums&gt;'))) – tā darīju 6.3. nodaļas pārbaudēs. Visa ievades skripta teksts – D pielikumā.")
h2("6.3. Shēmas pārbaudes darbība")
p("Pārbaudīju, vai shēma tiešām aizsargā datus. Mēģināju ievadīt divus nepareizus pasūtījumus:")
table(["Kļūda dokumentā", "XML (XSD shēma)", "JSON (JSON shēma)"], [
    ["statuss = \"pazudis\" (nav uzskaitījumā)", "ORA-64464, LSX-00290: invalid enumeration choice \"pazudis\"", "ORA-40875: JSON schema validation error"],
    ["elements datums novietots aiz klients", "LSX-00213: only 0 occurrences of particle \"datums\", minimum is 1", "dokuments pieņemts (1 row inserted)"]])
p("Abas shēmas nepareizo statusu noraidīja, bet XML kļūdas ziņojums precīzi pasaka, kas un kur ir nepareizi, JSON – tikai to, ka shēma nav izpildīta. Otrā pārbaude parāda principiālu atšķirību: XSD xs:sequence prasa noteiktu elementu secību, bet JSON objektā lauku secībai nav nozīmes, tāpēc tas nav kļūda. Tās pašas četras pārbaudes atkārtoju otrajā vidē ar skriptu 06_shemu_parbaude.sql (H pielikums) – rezultāts tāds pats (ORA-64464 ar LSX-00290 un LSX-00213, ORA-40875, „1 row created”).")

h2("6.4. Ievade ar SQL*Loader (pasūtījumi)")
p("SQL*Loader ir klienta programma, kas datus nolasa no teksta faila uz diska, tāpēc FreeSQL vidē to nevarēja izmantot, un šo variantu izpildīju otrajā vidē (Docker). Datu failus izveidoju ar to pašu paketi DATI (SQL*Plus SPOOL, skripts 13b_datu_faili.sql): katrā rindā ir pasūtījuma numurs un viss dokuments, atdalīti ar „|” (5000 rindas; XML fails 2,6 MB, JSON – 2,1 MB). Dati tika ievadīti tabulās PASUTIJUMI_XML_SL un PASUTIJUMI_JSON_SL, kurām ir tieši tāda pati definīcija kā PASUTIJUMI_XML un PASUTIJUMI_JSON (tā pati XSD un JSON shēma).")
c(rd("sql", "pasutijumi_xml.ctl"))
c("sqlldr userid=DRAUGS/***@//localhost/FREEPDB1 control=pasutijumi_xml.ctl log=sqlldr_pasutijumi_xml.log\n"
  "sqlldr userid=DRAUGS/***@//localhost/FREEPDB1 control=pasutijumi_json.ctl log=sqlldr_pasutijumi_json.log")
c('''Table PASUTIJUMI_XML_SL:
  5000 Rows successfully loaded.
  0 Rows not loaded due to data errors.
Elapsed time was:     00:00:02.68

Table PASUTIJUMI_JSON_SL:
  5000 Rows successfully loaded.
  0 Rows not loaded due to data errors.
Elapsed time was:     00:00:00.25''')
cap("6.1. tabula. Pasūtījumu ievade otrajā vidē (5000 dokumentu)")
table(["Ievades veids", "XML", "JSON", "XML / JSON"], [
    ["SQL*Loader (Elapsed time no žurnāla)", "2,68 s", "0,25 s", "10,7×"],
    ["Teksts ar konstruktoru (bez ģenerēšanas laika)", "1,27 s", "0,21 s", "6,0×"]])
p("Abos formātos ielādētas visas 5000 rindas (0 noraidītu). Pēc ielādes salīdzināju katru dokumentu ar 6.2. nodaļā ievadīto (XMLSerialize / JSON_SERIALIZE pēc ID) – atšķirību nav (0 un 0). SQL*Loader ir lēnāks par PL/SQL ievadi, jo katrs dokuments tiek pārsūtīts no klienta programmas uz serveri, bet XML ievade arī šeit ir daudzkārt lēnāka nekā JSON – XML parsēšana un pārbaude pret XSD ir dārgāka.")

# ------------------------------------------------------------------ 7
h1("7. XMLTable vaicājumi")
p("XMLTable pārveido XML dokumentu (vai tā daļu) relāciju rindās un kolonās: pirmais arguments ir XQuery izteiksme, kas nosaka, kas būs rinda, bet COLUMNS – kā no katras rindas iegūt kolonu vērtības (PATH relatīvi pret rindas elementu, @ – atribūts).")
h2("7.1. T1 – produktu atlikumi Rīgas noliktavā")
p("Vienam produktam var būt vairāki atlikumi, tāpēc vajag divus XMLTable: pirmais izvelk produkta laukus un noliktavas fragmentu kā XMLType kolonu, otrais (pakārtotais) izvērš šo fragmentu rindās.")
c(block("05_xml_vaicajumi.sql", "T1"))
c('''KODS   NOSAUKUMS                   CENA    VIETA   ATLIKUMS
P0001  Dzintars Tastatūra J111     82.18   Rīga    9
P0007  Nordtek Austiņas K943       160.32  Rīga    21
P0013  Lumo Austiņas O440          238.46  Rīga    13''')
p("Rezultāta pirmās 3 no 49 rindām. Vidējais izpildes laiks 4,84 ms.")
h2("7.2. T2 – ieņēmumi pa produktu kategorijām (divas XML tabulas)")
p("Šajā vaicājumā savienoju abas XML tabulas: pasūtījuma rindas (no PASUTIJUMI_XML) ar produkta kategoriju (no PRODUKTI_XML) pēc produkta koda.")
c(block("05_xml_vaicajumi.sql", "T2"))
c('''KATEGORIJA      RINDU_SK   GAB    IENEMUMI
Elektronika     544        1339   296044.28
Apģērbs         539        1357   293608.72
Rotaļlietas     530        1373   291509.01
…               …          …      …''')
p("6 rindas. Vidējais izpildes laiks 4022 ms – daudz ilgāk nekā citiem vaicājumiem; iemeslu noskaidroju 16.1. nodaļā.")

# ------------------------------------------------------------------ 8
h1("8. XMLQuery vaicājumi")
p("XMLQuery izpilda XQuery izteiksmi pār dokumentu un atgriež XML fragmentu (RETURNING CONTENT). Ar to var ne tikai atlasīt, bet arī veidot jaunus XML elementus. XMLExists WHERE rindā atlasa dokumentus, kuros XQuery izteiksme atrod vismaz vienu mezglu. Lai rezultātu varētu izvadīt kā tekstu, izmantoju XMLSerialize.")
h2("8.1. Q1 – pasūtījuma kopsavilkums (XQuery FLWOR)")
p("Katram Liepājas klienta pasūtījumam ar kurjera piegādi viena XQuery izteiksme izveido jaunu elementu kopsavilkums ar rindu skaitu, preču skaitu un dārgāko rindu (daudzums × cena). FLWOR izteiksmē let piešķir mainīgajam visas rindas, bet count, sum, max aprēķina vērtības tieši dokumentā.")
c(block("05_xml_vaicajumi.sql", "Q1"))
c('''ID  KOPSAVILKUMS
56  <kopsavilkums nr="100056" klients="K0179"><rindas>1</rindas><preces>4</preces><dargaka_rinda>861.44</dargaka_rinda></kopsavilkums>
79  <kopsavilkums nr="100079" klients="K0611"><rindas>2</rindas><preces>6</preces><dargaka_rinda>611.43</dargaka_rinda></kopsavilkums>''')
p("172 rindas. Vidējais izpildes laiks 39,3 ms.")
h2("8.2. Q2 – pasūtījuma rindas ar 4 vienādām precēm")
p("No piegādātajiem pasūtījumiem, kuros ir rinda ar daudzumu 4, XMLQuery atgriež tikai šīs rindas (predikāts [@daudzums = 4] XPath izteiksmē).")
c(block("05_xml_vaicajumi.sql", "Q2"))
c('''ID   RINDAS
1    <rinda produkts="P0040" daudzums="4" cena="391.59"/>''')
p("1191 rinda. Vidējais izpildes laiks 73,4 ms.")

# ------------------------------------------------------------------ 9
h1("9. XMLCast vaicājumi")
p("XMLCast pārvērš XMLQuery atgriezto mezglu par SQL skalāru vērtību ar norādītu tipu (number, date, varchar2). Tā iegūst atsevišķas vērtības, ko var izmantot WHERE, GROUP BY un agregātfunkcijās.")
h2("9.1. C1 – atcelto pasūtījumu saraksts virs 1000 EUR")
c(block("05_xml_vaicajumi.sql", "C1"))
c('''NR      DATUMS      UZVARDS   SUMMA
100004  2025-11-30  Kalniņš   3082.11
100018  2025-02-02  Vītols    2988.53''')
p("486 rindas. Vidējais izpildes laiks 31,5 ms.")
h2("9.2. C2 – pasūtījumi pa piegādes veidiem")
c(block("05_xml_vaicajumi.sql", "C2"))
c('''VEIDS     SKAITS  KOPSUMMA    VID_SUMMA
kurjers   1254    1970988.17  1571.76
pakomāts  2490    3977739.50  1597.49
veikals   1256    2001494.39  1593.55''')
p("Vidējais izpildes laiks 18,8 ms. XMLCast vaicājumi ir gari, jo katrai vērtībai jāraksta pilna konstrukcija XMLCast(XMLQuery(… PASSING … RETURNING CONTENT) AS tips), turklāt GROUP BY izteiksme jāatkārto.")

# ------------------------------------------------------------------ 10
h1("10. XML datu izvadīšana relāciju datu veidā")
p("Ar XMLTable no visiem pasūtījumu dokumentiem izveidoju divas parastas relāciju tabulas (CREATE TABLE … AS SELECT): PASUTIJUMI_REL (viena rinda katram pasūtījumam) un RINDAS_REL (viena rinda katrai pasūtījuma rindai). Tā dokumenta hierarhija pasūtījums → rindas kļūst par divām tabulām ar saiti 1:N. FOR ORDINALITY kolona dod rindas kārtas numuru dokumentā. Pēc tam pievienoju primāro un ārējo atslēgu.")
c(block("08_transformacijas.sql", "8"))
c('''PASUTIJUMI    RINDAS
      5000     15002

NR      STATUSS    DATUMS      KLIENTS  UZVARDS  PILSETA  PIEGADE  SUMMA
100001  piegādāts  2025-11-05  K0418    Vītols   Rīga     veikals  2979.55
100002  jauns      2025-07-17  K0066    Kalniņš  Rīga     veikals  1327.21

NR      RINDAS_NR  PRODUKTS  DAUDZUMS  CENA
100001  1          P0040     4         391.59
100001  2          P0059     3         308.2
100001  3          P0042     1         152.97''')

# ------------------------------------------------------------------ 11
h1("11. Relāciju datu izvadīšana XML formātā")
p("Pretējā virzienā no relāciju tabulām izveidoju XML dokumentu katram Valmieras klientam ar viņa piegādātajiem pasūtījumiem. XMLElement veido elementu, XMLAttributes – atribūtus, XMLForest – vairākus elementus no kolonām, bet XMLAgg savāc vairāku rindu elementus vienā (GROUP BY klients). Salīdzinājumam to pašu izveidoju arī ar JSON funkcijām JSON_OBJECT un JSON_ARRAYAGG.")
c(block("08_transformacijas.sql", "9").split("\n-- Tas pats ar JSON")[0])
XMLR = '''<klients id="K0207">
  <uzvards>Priede</uzvards>
  <pasutijumi>
    <pasutijums nr="101401">
      <datums>2025-01-30</datums>
      <summa>1187.49</summa>
      <rindas>2</rindas>
    </pasutijums>
    <pasutijums nr="104802">
      <datums>2025-03-25</datums>
      <summa>1599.75</summa>
      <rindas>3</rindas>
    </pasutijums>
    <pasutijums nr="103557">
      <datums>2025-04-09</datums>
      <summa>1145.93</summa>
      <rindas>3</rindas>
    </pasutijums>
    <pasutijums nr="103311">
      <datums>2025-09-04</datums>
      <summa>1549.81</summa>
      <rindas>3</rindas>
    </pasutijums>
    <pasutijums nr="101028">
      <datums>2025-12-01</datums>
      <summa>1035.71</summa>
      <rindas>5</rindas>
    </pasutijums>
    <pasutijums nr="104930">
      <datums>2026-03-29</datums>
      <summa>1520.73</summa>
      <rindas>2</rindas>
    </pasutijums>
  </pasutijumi>
  <kopsumma>8039.42</kopsumma>
</klients>'''
rows = [("101401", "2025-01-30", "1187.49", "2"), ("104802", "2025-03-25", "1599.75", "3"),
        ("103557", "2025-04-09", "1145.93", "3"), ("103311", "2025-09-04", "1549.81", "3"),
        ("101028", "2025-12-01", "1035.71", "5"), ("104930", "2026-03-29", "1520.73", "2")]
JSONR = '{\n  "id": "K0207",\n  "uzvards": "Priede",\n  "pasutijumi": [\n' + ",\n".join(
    '    {\n      "nr": %s,\n      "datums": "%s",\n      "summa": %s,\n      "rindas": %s\n    }' % r for r in rows) + \
    '\n  ],\n  "kopsumma": 8039.42\n}'
H.append("<table>\n<thead><tr><th>XML rezultāts (klients K0207)</th><th>JSON rezultāts (tas pats klients)</th></tr></thead>\n"
         "<tbody><tr><td>%s</td><td>%s</td></tr></tbody>\n</table>\n" % (code(XMLR), code(JSONR)))
p("Abi varianti ir līdzīgi garumā; JSON variantā nav jāizvēlas starp atribūtu un elementu, bet XML variantā var precīzi noteikt dokumenta formu (piemēram, nr kā atribūts).")

# ------------------------------------------------------------------ 12
h1("12. XML dokumenti JSON valodā")
p("Abus dokumentus pārrakstīju JSON valodā un atvēru <b>Code Beautify JSON Viewer</b> redaktorā. Pārrakstot bija jāpieņem lēmumi, jo JSON nav atribūtu: XML atribūti kļuva par parastiem laukiem (nr, statuss, id), elementi ar atribūtu un vērtību (piem. &lt;cena valuta=\"EUR\"&gt;160.32&lt;/cena&gt;) – par objektu \"cena\": {\"summa\": 160.32, \"valuta\": \"EUR\"}, bet atkārtojami elementi – par masīviem (rindas, noliktava, ipasibas). JSON skaitļiem un loģiskajām vērtībām ir tips jau dokumentā (aktivs: true, daudzums: 4), XML tie ir teksts, un tipu nosaka tikai shēma.")
img(os.path.join(IM, "i-003.png"), "json1"); cap("5. attēls. Produkta JSON dokuments un tā koka attēlojums JSON redaktorā")
img(os.path.join(IM, "i-004.png"), "json2"); cap("6. attēls. Pasūtījuma JSON dokuments un tā koka attēlojums")
p("Redaktorā pamanīju, ka koka skatā cena 308.20 tiek rādīta kā 308.2 un piegādes cena 0.00 kā 0 – JSON skaitlim nav fiksēta formāta, tāpēc beigu nulles pazūd. XML dokumentā vērtība paliek tieši tāda, kā ierakstīta.")
c(rd("dokumenti", "pasutijums_100001.json"))
p("<b>JSON shēmas.</b> Līdzīgi XSD, JSON shēmas noģenerēju no parauga dokumentiem ar rīku genson un papildināju ar uzskaitījumiem (enum) statusam un piegādes veidam, kā arī ar ierobežojumiem minItems un minimum. Paraugu atbilstību shēmām pārbaudīju ar Python jsonschema. Shēmas ir B pielikumā tabulu definīcijās.")

# ------------------------------------------------------------------ 13
h1("13. JSON tabulas un datu ievade")
p("JSON tabulām izmantoju 23ai/26ai datu tipu JSON: dokuments ievades brīdī tiek parsēts un glabājas Oracle binārajā formātā OSON. VALIDATE '…' kolonas definīcijā norāda JSON shēmu, ar kuru tiek pārbaudīts katrs ievadītais dokuments (6.3. nod.). Tabulu struktūra atbilst XML tabulām, tikai produktiem JSON gadījumā izveidoju primārās atslēgas kolonu KODS (JSON tipam nav objektu tabulas analoga).")
c('''create table PRODUKTI_JSON(
  KODS  varchar2(5) primary key,
  DOK   JSON VALIDATE '{"type":"object","properties":{"kods":{"type":"string"}, ... }');
create table PASUTIJUMI_JSON(
  ID      number(6) primary key,
  IEVADE  varchar2(10),
  DOK     JSON VALIDATE '{"type":"object","properties":{"nr":{"type":"integer"},
                          "statuss":{"type":"string","enum":["jauns","apmaksāts", ...]}, ... }');''')
p("Dati ievadīti tieši tāpat kā XML gadījumā: produkti no BLOB (JSON(SATURS), produkta kods ar json_value(SATURS,'$.kods')), pasūtījumi no teksta (JSON(DATI.PASUTIJUMS_JSON(i))). SQL*Loader variants abiem formātiem – 6.4. nodaļā.")
table(["Ievade", "Dokumenti", "XML, ms", "JSON, ms", "XML / JSON"], [
    ["Produkti no BLOB", "300", "237", "72", "3,3×"],
    ["Pasūtījumi no teksta (bez ģenerēšanas laika)", "5000", "2263", "568", "4,0×"]])
p("JSON ievade bija 3–4 reizes ātrāka. Abos gadījumos tiek veikta parsēšana, pārbaude pret shēmu un pārveidošana binārā formā, tātad XML gadījumā šis darbs ir dārgāks (XML parsētājs, XSD pārbaude ar elementu secību un tipiem).")

# ------------------------------------------------------------------ 14
h1("14. Datu izgūšana no JSON tabulām")
p("Katram XML vaicājumam uzrakstīju analogu JSON vaicājumu. Visi pāri atgrieza vienādu rindu skaitu, un vaicājumiem T, C kontrolsummas sakrita (Q1/Q2 rezultāts ir dažādos formātos – XML un JSON tekstā, tāpēc tos salīdzināju pēc rindu skaita un satura paraugiem).")
h2("14.1. JT1 un JT2 (JSON_TABLE, atbilst T1, T2)")
p("JSON_TABLE ir XMLTable analogs. Galvenā atšķirība – NESTED PATH '$.noliktava[*]' ļauj izvērst iekšējo masīvu tajā pašā JSON_TABLE, tāpēc nevajag otru funkcijas izsaukumu un starpkolonu.")
c(block("07_json_vaicajumi.sql", "JT1"))
c(block("07_json_vaicajumi.sql", "JT2"))
h2("14.2. JQ1 un JQ2 (atbilst Q1, Q2)")
p("JSON valodā nav XQuery analoga, ar ko vienā izteiksmē varētu izveidot jaunu dokumentu ar aprēķiniem. Kopsavilkumu veidoju ar SQL funkciju JSON_OBJECT, rindu skaitu un daudzumu summu ar ceļa izteiksmju funkcijām size() un sum(), bet dārgāko rindu (daudzums × cena) – ar apakšvaicājumu, jo SQL/JSON ceļa valodā nevar reizināt divus laukus. JSON_EXISTS ar filtru ?( … ) aizstāj XMLExists, bet JSON_QUERY ar filtru – XMLQuery.")
c(block("07_json_vaicajumi.sql", "JQ1"))
c('''ID  KOPSAVILKUMS
56  {"nr":100056,"klients":"K0179","rindas":1,"preces":4,"dargaka_rinda":861.44}
79  {"nr":100079,"klients":"K0611","rindas":2,"preces":6,"dargaka_rinda":611.43}''')
c(block("07_json_vaicajumi.sql", "JQ2"))
c('''ID  RINDAS
1   [{"produkts":"P0040","daudzums":4,"cena":391.59}]
3   [{"produkts":"P0013","daudzums":4,"cena":238.46},{"produkts":"P0281","daudzums":4,"cena":23.38}]''')
h2("14.3. JC1 un JC2 (JSON_VALUE, atbilst C1, C2)")
p("XMLCast(XMLQuery(…)) analogs ir viena funkcija JSON_VALUE ar RETURNING klauzulu – tā gan atrod vērtību, gan pārvērš tipu.")
c(block("07_json_vaicajumi.sql", "JC1"))
c(block("07_json_vaicajumi.sql", "JC2"))

# ------------------------------------------------------------------ 15
h1("15. Ātrdarbības rezultātu apkopojošā tabula")
h2("15.1. Rezultāti FreeSQL vidē")
cap("15.1. tabula. XML un JSON vaicājumu izpildes laiks (pirmā izpilde un 5 atkārtojumu vidējais)")
table(["Pāris", "XML funkcijas", "JSON funkcijas", "Rindas", "XML pirmā, ms", "JSON pirmā, ms", "XML vid., ms", "JSON vid., ms", "XML / JSON", "Rezultāts sakrīt"], [
    ["T1 / JT1", "XMLTable", "JSON_TABLE + NESTED PATH", "49", "25,99", "4,28", "4,84", "1,28", "<b>3,8×</b>", "jā (kontrolsumma)"],
    ["T2 / JT2", "XMLTable (2 tabulas)", "JSON_TABLE (2 tabulas)", "6", "3985", "697", "4022", "688", "<b>5,8×</b>", "jā (kontrolsumma)"],
    ["Q1 / JQ1", "XMLQuery (FLWOR)", "JSON_OBJECT + JSON_EXISTS", "172", "75,00", "14,71", "39,30", "7,34", "<b>5,4×</b>", "jā (rindu skaits)"],
    ["Q2 / JQ2", "XMLQuery + XMLExists", "JSON_QUERY + JSON_EXISTS", "1191", "108", "15,72", "73,36", "11,96", "<b>6,1×</b>", "jā (rindu skaits)"],
    ["C1 / JC1", "XMLCast", "JSON_VALUE", "486", "34,70", "14,21", "31,54", "6,96", "<b>4,5×</b>", "jā (kontrolsumma)"],
    ["C2 / JC2", "XMLCast + GROUP BY", "JSON_VALUE + GROUP BY", "3", "21,98", "8,86", "18,78", "6,95", "<b>2,7×</b>", "jā (kontrolsumma)"],
    ["Ievade", "XMLType(BLOB / CLOB)", "JSON(BLOB / CLOB)", "5300", "", "", "2500", "640", "<b>3,9×</b>", "jā (skaits katrā tabulā)"]])
img(os.path.join(IM, "fig7.png"), "fig7"); cap("7. attēls. Vaicājumu vidējais izpildes laiks (logaritmiskā skala)")
img(os.path.join(IM, "fig8.png"), "fig8"); cap("8. attēls. Datu ievades laiks un pasūtījuma dokumenta izmērs tekstā un glabāšanā")
p("<b>Rezultātu komentārs.</b> Visos sešos vaicājumu pāros JSON vaicājums bija ātrāks – vidēji 2,7 līdz 6,1 reizes (T2 – 5,8 reizes). Lielākā atšķirība bija vaicājumos, kuros jāizvērš un jāfiltrē dokumenta iekšējie saraksti (Q2 – 6,1×, T2 – 5,8×, Q1 – 5,4×). Mazākā – C2, kur no katra dokumenta jāpaņem tikai divas vērtības (2,7×). Arī pirmajā izpildē JSON bija ātrāks visos pāros. Pirmās izpildes laiks XML vaicājumiem bieži bija ievērojami lielāks par vidējo (T1 26,0 ms pret 4,8 ms, Q1 75,0 pret 39,3 ms), jo XML vaicājuma parsēšanas laikā Oracle pārraksta XQuery/XPath izteiksmes (XML query rewrite).")
p("<b>Izmērs:</b> teksta formā XML pasūtījums ir lielāks (vidēji 578 B pret 415 B, jo katram elementam ir atverošā un aizverošā birka), bet glabāšanā tieši otrādi – binārais XML ar shēmu aizņem 271 B, OSON – 489 B (tabulas segmenti 2048 KB pret 3072 KB). Binārajā XML ar shēmu elementu nosaukumi tiek aizstāti ar īsiem identifikatoriem no shēmas, bet OSON katrā dokumentā glabā savu lauku nosaukumu vārdnīcu, lai dokumentu varētu lasīt bez ārējas shēmas. Tātad JSON ātrumu „samaksā” ar lielāku vietu.")

h2("15.2. Rezultātu atkārtojamība otrā vidē")
p("Tos pašus mērījumus (09_merijumi.sql bez izmaiņām) izpildīju otrajā vidē (Docker). 15.2. tabulā ir 5 atkārtojumu vidējais un mediāna, 15.3. tabulā – visi atsevišķie mērījumi.")
cap("15.2. tabula. Vaicājumu izpildes laiks otrajā vidē un salīdzinājums ar FreeSQL")
table(["Pāris", "XML vid., ms", "JSON vid., ms", "XML/JSON (vid.)", "XML med., ms", "JSON med., ms", "XML/JSON (med.)", "FreeSQL XML/JSON"], [
    ["T1 / JT1", "3,28", "0,99", "3,3×", "1,51", "0,62", "2,4×", "3,8×"],
    ["T2 / JT2", "2784,51", "528,35", "5,3×", "2787,57", "526,05", "5,3×", "5,8×"],
    ["Q1 / JQ1", "28,58", "5,84", "4,9×", "22,99", "4,87", "4,7×", "5,4×"],
    ["Q2 / JQ2", "48,49", "8,84", "5,5×", "40,52", "8,11", "5,0×", "6,1×"],
    ["C1 / JC1", "22,95", "5,07", "4,5×", "22,63", "4,48", "5,1×", "4,5×"],
    ["C2 / JC2", "13,88", "6,00", "2,3×", "13,55", "5,76", "2,4×", "2,7×"]])
p("Absolūtie laiki ir mazāki (ātrāks dators), bet secība ir tāda pati: JSON ātrāks visos sešos pāros, lielākā atšķirība – Q2, T2, Q1, mazākā – C2. Arī T2 izpildes plāns ir tāds pats (MERGE JOIN CARTESIAN, optimizatora novērtējums 4087G rindu). Rindu skaits visos pāros sakrīt, T un C pāriem sakrīt arī kontrolsumma.")
cap("15.3. tabula. Visi mērījumi otrajā vidē, ms (1. kolona – pirmā izpilde, tad 5 atkārtojumi)")
meas = []
for l in rd("rezultati", "15_kopsavilkums.txt").split("== XML/JSON")[0].splitlines()[2:]:
    f = l.split()
    if len(f) >= 13:
        meas.append([f[0]] + [x.replace(".", ",") for x in f[1:7]] + [f[7].replace(".", ","), f[8].replace(".", ","), f[11]])
table(["Kods", "Pirmā", "1.", "2.", "3.", "4.", "5.", "Vid.", "Med.", "Rindas"], meas)
p("Piezīme par metodi: 5 atkārtojumu pirmajā (kopā 2. izpildē) laiks vēl ir paaugstināts (piem., T1: 10,6 ms, pēc tam ~1,5 ms), tāpēc vidējais ir lielāks par mediānu. Mediāna šo ietekmi izslēdz.")

# ------------------------------------------------------------------ 16
h1("16. Papildu eksperimenti")
h2("16.1. Kāpēc T2 bija tik lēns un kā to labot")
p("T2 XML variants ilga 4 sekundes, kas ir daudz 5000 dokumentiem. Apskatīju izpildes plānu (EXPLAIN PLAN):")
c('''| Id | Operation               | Name           | Rows  | Cost (%CPU)|
|  0 | SELECT STATEMENT        |                | 4087G | 1366G   (1)|
|  1 |  SORT ORDER BY          |                | 4087G | 1366G   (1)|
|  2 |   HASH GROUP BY         |                | 4087G | 1366G   (1)|
|  3 |    NESTED LOOPS         |                | 4087G | 1366G   (1)|
|  4 |     NESTED LOOPS        |                |   50G | 166M    (1)|
|  5 |      MERGE JOIN CARTESIAN|               | 6126K | 208K    (1)|
|  6 |       NESTED LOOPS      |                | 20420 | 136K    (1)|
|  7 |        TABLE ACCESS FULL | PASUTIJUMI_XML |  5000 |   68   (0)|
|* 8 |        XPATH EVALUATION |                |       |            |
|  9 |       BUFFER SORT       |                |   300 | 208K    (1)|
| 10 |        TABLE ACCESS FULL | PRODUKTI_XML  |   300 |    4   (0)|
| 11 |      XPATH EVALUATION   |                |       |            |
|*12 |     XPATH EVALUATION    |                |       |            |
   8 - filter(CAST("P"."C_01$" AS varchar2(12)) = 'piegādāts' AND ...)
  12 - filter(CAST("P1"."C_01$" AS varchar2(5)) = CAST("P2"."C_01$" AS varchar2(5)))''')
p("Plānā redzams, ka optimizators nezina, cik rindu atgriezīs XMLTable (XPATH EVALUATION), un novērtē 4087 miljardus rindu. Tāpēc tas izvēlas MERGE JOIN CARTESIAN: katrs pasūtījums tiek savienots ar visiem 300 produktiem, un tikai pēc tam (Id 11, 12) katram pārim no jauna tiek izvērstas pasūtījuma rindas un salīdzināts kods. JSON plānā ir tas pats Dekarta reizinājums, bet tur statusa un datuma filtrs tiek iestrādāts tieši tabulas lasīšanā (JSON_EXISTS2 … FORMAT OSON), tāpēc Dekarta reizinājumā nonāk mazāk pasūtījumu – 688 ms. Otrajā vidē (skripts 11_izpildes_plani.sql) plāns bija tieši tāds pats.")
p("Lai to pārbaudītu, pārrakstīju vaicājumu: vispirms atsevišķi relāciju formā iegūstu produktu kodus/kategorijas un pasūtījumu rindas (WITH apakšvaicājumi), un tikai tad tos savienoju (pilns teksts – G pielikumā).")
table(["Variants", "XML, ms", "JSON, ms"], [
    ["T2 / JT2 – sākotnējais vaicājums", "4022", "688"],
    ["WITH … /*+ MATERIALIZE */ (produktu saraksts atsevišķi)", "~3945", "~17"],
    ["WITH … where rownum &gt; 0 (abi saraksti atsevišķi)", "~28", "–"],
    ["Tikai pasūtījumu rindu izvēršana XML (bez savienojuma)", "~26", "–"]])
p("JSON variantā pietika ar MATERIALIZE norādi – laiks samazinājās no 688 ms līdz ~17 ms (40 reizes). XML variantā MATERIALIZE norāde netika ievērota: plāns palika tieši tāds pats, jo XML vaicājuma pārrakstīšana apvieno WITH apakšvaicājumu ar galveno vaicājumu. Palīdzēja tikai „triks” ar rownum &gt; 0, kas aizliedz apakšvaicājuma apvienošanu – tad T2 izpildījās 28 ms (140 reizes ātrāk) un atgrieza to pašu rezultātu (kontrolsumma sakrita). Otrajā vidē rezultāts līdzīgs: XML ar MATERIALIZE – 2805 ms (nemainījās), ar rownum &gt; 0 – 20 ms (sākotnēji 2785 ms); JSON ar MATERIALIZE – 15 ms (sākotnēji 528 ms). Secinājums: lēnums nebija XML formāta dēļ (rindu izvēršana aizņem tikai ~26 ms), bet optimizatora sliktās izvēles dēļ, un XML gadījumā to ir grūtāk ietekmēt.")
h2("16.2. Indeksu ietekme (XMLIndex un JSON funkciju indekss)")
p("Pārbaudīju, vai C1/JC1 (filtrs pēc statusa un summas) var paātrināt ar indeksu. XML gadījumā izveidoju XMLIndex ar strukturēto komponenti – tas no katra dokumenta izvelk norādītās vērtības relāciju tabulā PAS_XML_ST, uz kuras var veidot parastu B-koka indeksu. JSON gadījumā izveidoju funkciju indeksu uz JSON_VALUE izteiksmēm.")
c(lines("10_papildu.sql", 114, 122))
table(["Vaicājums", "Bez indeksa, ms", "Ar indeksu, ms (5 izp. vid.)", "Ar indeksu, 2.–5. izp., ms", "Plānā"], [
    ["C1 (XML)", "31,5", "15,0", "~9,5", "HASH JOIN RIGHT SEMI ar PAS_XML_ST"],
    ["JC1 (JSON)", "7,0", "6,4", "~5,6", "TABLE ACCESS FULL – indekss netika izmantots"],
    ["C2 (XML)", "18,8", "38,7", "~36", "vērtības katrai rindai no PAS_XML_ST pēc RID indeksa"],
    ["JC2 (JSON)", "7,0", "5,7", "~5,0", "TABLE ACCESS FULL"]])
p("XMLIndex C1 vaicājumu paātrināja 2,1 reizes pēc 5 izpilžu vidējā (31,5 → 15,0 ms) un ~3 reizes, ja neņem vērā pirmās izpildes pēc indeksa izveides (~9,5 ms); filtrs tiek pielietots strukturētajai tabulai (827 novērtētās rindas), un XML tiek atvērts tikai atlasītajiem dokumentiem. Otrajā vidē rezultāts līdzīgs: vidējais 22,95 → 10,26 ms (2,2×), mediāna 22,63 → 7,07 ms (3,2×). Toties C2 (agregācija pār visiem dokumentiem) ar indeksu kļuva 2 reizes lēnāks, jo optimizators katru vērtību ņem no strukturētās tabulas ar atsevišķu meklēšanu indeksā. JSON funkciju indeksu optimizators neizmantoja – nosacījumam atbilst ~10 % dokumentu, un pilna OSON lasīšana ir lēta. Pat ar XMLIndex XML C1 (15,0 ms vidēji) bija lēnāks par JSON bez indeksa (7,0 ms vidēji). Indeksi aizņēma: PAS_XML_ST 448 KB + indekss 192 KB, PAS_JSON_IX 192 KB.")

# ------------------------------------------------------------------ 17
h1("17. XML un JSON lietošanas salīdzinājums")
table(["Kritērijs", "XML (XMLType)", "JSON (JSON tips)"], [
    ["Tabulas definēšana", "Shēma vispirms jāreģistrē ar DBMS_XMLSCHEMA (garš PL/SQL bloks), tikai tad tabula ar STORE AS BINARY XML XMLSCHEMA … ELEMENT …", "Kolona JSON, shēma tieši kolonas definīcijā (VALIDATE '…'); nekas nav jāreģistrē"],
    ["Shēmas pārbaude", "Ļoti stingra: tipi, uzskaitījumi, elementu secība; kļūdas ziņojums precīzi norāda vietu (LSX-00290, LSX-00213)", "Tipi, enum, obligātie lauki; lauku secība nav svarīga; kļūdas ziņojums vispārīgs (ORA-40875)"],
    ["Dokumenta struktūra", "Jāizvēlas starp elementu un atribūtu; vērtības ir teksts, tipu nosaka shēma", "Tikai objekti, masīvi un vērtības; skaitļiem un true/false tips jau dokumentā; skaitļu formāts (308.20 → 308.2) netiek saglabāts"],
    ["Relāciju rindu iegūšana", "XMLTable; iekšējam sarakstam vajag otru XMLTable un starpkolonu XMLType", "JSON_TABLE ar NESTED PATH – viens izsaukums"],
    ["Atsevišķa vērtība", "XMLCast(XMLQuery('…' PASSING … RETURNING CONTENT) AS tips) – gari vaicājumi", "JSON_VALUE(dok, '$.…' RETURNING tips) vai punktu notācija pj.DOK.nr.number()"],
    ["Dokumentu veidošana un aprēķini vaicājumā", "XQuery FLWOR – viena izteiksme ar let, count, sum, max un jaunu elementu konstruktoriem", "JSON_OBJECT, JSON_ARRAYAGG; aprēķiniem starp laukiem vajag apakšvaicājumu ar JSON_TABLE"],
    ["Relāciju dati → dokuments", "XMLElement, XMLAttributes, XMLForest, XMLAgg", "JSON_OBJECT, JSON_ARRAYAGG (līdzīgs garums)"],
    ["Optimizācija", "Optimizators nezina XMLTable rindu skaitu; MATERIALIZE netika ievērots (16.1. nod.); XMLIndex palīdz filtrēšanai, bet var palēnināt agregāciju", "Filtri tiek iestrādāti tabulas lasīšanā; norādes (MATERIALIZE) darbojas"],
    ["Speciālie simboli SQL rīkā", "–", "&amp;&amp; JSON filtros FreeSQL uztver kā aizstājējmainīgo – vajadzēja SET DEFINE OFF"],
    ["Ātrums (šajā darbā)", "Vaicājumi 2,7–6,1× lēnāki, ievade 3–4× lēnāka (SQL*Loader – 10,7×)", "Ātrāks visos 6 vaicājumu pāros un visos ievades veidos"],
    ["Vieta", "Kompaktāks glabāšanā: 271 B/dokumentā", "489 B/dokumentā (OSON ar lauku nosaukumiem)"]])

# ------------------------------------------------------------------ 18
h1("18. Secinājumi")
ol(["<b>Ātrdarbība.</b> Ar vienādiem datiem un vienādiem rezultātiem JSON bija ātrāks visos sešos vaicājumu pāros – 2,7 līdz 6,1 reizes – un arī datu ievadē (3–4 reizes, ar SQL*Loader – 10,7 reizes). Tāda pati secība apstiprinājās arī otrajā vidē. Atšķirība bija lielākā tur, kur jāizvērš un jāfiltrē dokumenta iekšējie saraksti, un mazākā, kur no dokumenta jāpaņem tikai pāris vērtību. Viens no iemesliem ir formātos: OSON ir veidots ātrai navigācijai pa laukiem (lauku vārdnīca un nobīdes katrā dokumentā), un JSON filtrus optimizators iestrādā jau tabulas lasīšanā.",
    "<b>Glabāšana.</b> JSON ātrums nav „par brīvu” – OSON dokuments aizņēma 1,8 reizes vairāk vietas nekā binārais XML ar shēmu, lai gan teksta formā XML ir lielāks. Ja svarīgāks ir apjoms (daudz līdzīgu dokumentu ar vienu shēmu), XML binārā glabāšana ar shēmu ir ekonomiskāka.",
    "<b>Optimizatora problēma XML gadījumā.</b> Lēnākais vaicājums (T2, 4 s) bija lēns nevis formāta, bet sliktā izpildes plāna dēļ: optimizators nezina, cik rindu atgriež XMLTable, un izvēlas Dekarta reizinājumu. Pārrakstot vaicājumu, to izdevās paātrināt 140 reizes (līdz 28 ms), taču XML gadījumā MATERIALIZE norāde nestrādāja un vajadzēja nestandarta paņēmienu. Praktiski tas nozīmē, ka sarežģītus XML vaicājumus ar savienojumiem vienmēr jāpārbauda ar izpildes plānu.",
    "<b>Indeksi.</b> XMLIndex ar strukturēto komponenti var būtiski paātrināt XML filtrēšanu (C1 2–3 reizes), bet tas nav universāls risinājums – agregācijas vaicājums ar to kļuva lēnāks, un pat ar indeksu XML bija lēnāks par JSON bez indeksa.",
    "<b>Izmantošanas ērtums.</b> JSON vaicājumi bija īsāki un vieglāk rakstāmi: JSON_VALUE aizstāj XMLCast(XMLQuery(…)), JSON_TABLE ar NESTED PATH aizstāj divus XMLTable, tabulas izveidei nav jāreģistrē shēma. XML priekšrocības ir stingrāka un saprotamāka datu pārbaude (precīzi kļūdu ziņojumi, elementu secība) un XQuery – vienā izteiksmē var aprēķināt vērtības un uzbūvēt jaunu dokumentu, kas JSON gadījumā prasīja apakšvaicājumu.",
    "<b>Atbilde uz darba jautājumu.</b> Šādiem ierakstu tipa datiem (produkti, pasūtījumi ar ligzdotiem sarakstiem) JSON ir gan ātrdarbīgāks, gan vieglāk izmantojams. XML ir vērts izvēlēties, ja dokumentiem jāatbilst stingrai, oficiālai struktūrai (piemēram, datu apmaiņa ar valsts iestādēm, e-rēķini pēc XSD standarta), ja svarīga elementu secība vai dokumenti satur tekstu ar iezīmēm (dokumentcentriski dokumenti), kā arī ja svarīgāka ir glabāšanas vieta."])

# ------------------------------------------------------------------ pielikumi
H.append("<p>PAGEBREAK</p>\n")
h1("Pielikumi")
p("Pielikumos A–G ir visi darbā izmantotie skripti tādā secībā, kādā tos izpildīju FreeSQL vidē, H pielikumā – papildu skripti otrajai videi. Skriptu komentāri (-- …) paskaidro komandas.")
APP = [("A pielikums. XSD un JSON shēmas", [("dokumenti", "produkts.xsd"), ("dokumenti", "pasutijums.xsd"),
                                            ("dokumenti", "produkts.schema.json"), ("dokumenti", "pasutijums.schema.json")]),
       ("B pielikums. Shēmu reģistrēšana un tabulu izveide", [("sql", "01_shemas.sql"), ("sql", "02_tabulas.sql")]),
       ("C pielikums. Testa datu ģenerators", [("sql", "03_generators.sql")]),
       ("D pielikums. Datu ievade", [("sql", "04_ievade.sql")]),
       ("E pielikums. XML un JSON vaicājumi", [("sql", "05_xml_vaicajumi.sql"), ("sql", "07_json_vaicajumi.sql")]),
       ("F pielikums. Transformācijas XML ↔ relāciju dati", [("sql", "08_transformacijas.sql")]),
       ("G pielikums. Mērīšanas pakete un papildu eksperimenti", [("sql", "09_merijumi.sql"), ("sql", "10_papildu.sql")]),
       ("H pielikums. Papildu skripti otrajai videi (Docker)", [("sql", "06_shemu_parbaude.sql"), ("sql", "11_izpildes_plani.sql"),
                                                              ("sql", "12_izmeri.sql"), ("sql", "13_sqlldr_tabulas.sql"),
                                                              ("sql", "13b_datu_faili.sql"), ("sql", "pasutijumi_xml.ctl"),
                                                              ("sql", "pasutijumi_json.ctl"), ("sql", "14_sqlldr_parbaude.sql")])]
for title, files in APP:
    h2(title)
    for d_, f in files:
        p("<b>%s</b>" % f)
        c(rd(d_, f))

open(OUT_HTML, "w", encoding="utf-8").write(
    '<!DOCTYPE html><html><head><meta charset="utf-8"></head><body>\n' + "".join(H) + "</body></html>")
subprocess.run(["pandoc", OUT_HTML, "-f", "html", "-t", "docx", "--reference-doc=" + REF, "-o", OUT], check=True)
print(OUT)
