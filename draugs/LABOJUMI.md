# Labojumi Dēvida Geka 4. praktiskajam darbam

Visi skaitļi šeit ir no reālas izpildes: Oracle AI Database 26ai Free 23.26.4 Docker konteinerā
(GitHub Actions, 4 vCPU AMD EPYC 9V45). Darba skripti izpildīti **bez izmaiņām**, papildus pievienoti
06, 11, 12, 13, 13b, 14 skripti un SQL*Loader vadības faili. Protokoli – `rezultati/`.

Svarīgi: atskaites galvenie mērījumi (15.1. tabula) paliek no FreeSQL. Docker izpilde ir **otrā vide**,
tās laiki citi (cits dators), tāpēc tos nedrīkst ierakstīt FreeSQL tabulā – tikai kā atsevišķu apakšnodaļu.

---

## 1. 1. attēls – jaunā tabulu diagramma

Aizstāt 1. attēlu ar `img/tabulas.png` (paraksts paliek: „1. attēls. Darbā izveidotās tabulas”).

## 2. 2. nodaļa „Ievads un darba vide” – pievienot rindkopu aiz „Vides ierobežojumi”

> Lai izpildītu arī SQL*Loader variantu un saglabātu pilnus izpildes protokolus, visus skriptus
> (bez izmaiņām) izpildīju vēl otrā vidē – Oracle AI Database 26ai Free (Release 23.26.4) Docker
> konteinerā GitHub Actions virtuālajā mašīnā (4 vCPU). Šajā vidē ir pieejama komandrinda un failu
> sistēma, tāpēc tur izpildīju SQL*Loader ievadi (6.4. nod.) un pārbaudīju 15. nodaļas rezultātu
> atkārtojamību (15.2. nod.). Absolūtie laiki abās vidēs atšķiras, tāpēc tie nav jaukti vienā tabulā.

## 3. 6. nodaļa – jauna apakšnodaļa 6.4 (un izdzēst teikumu „SQL*Loader. Trešo variantu FreeSQL vidē nevarēju izmantot…”)

> **6.4. Ievade ar SQL*Loader (pasūtījumi)**
>
> SQL*Loader ir klienta programma, kas datus nolasa no teksta faila uz diska, tāpēc šo variantu
> izpildīju Docker vidē. Datu failus izveidoju ar to pašu paketi DATI (SQL*Plus SPOOL): katrā rindā ir
> pasūtījuma numurs un viss dokuments, atdalīti ar „|” (5000 rindas; XML fails 2,6 MB, JSON – 2,1 MB).
> Dati tika ievadīti tabulās PASUTIJUMI_XML_SL un PASUTIJUMI_JSON_SL, kurām ir tieši tāda pati
> definīcija kā PASUTIJUMI_XML / PASUTIJUMI_JSON (tā pati XSD un JSON shēma).
>
> ```
> OPTIONS (ROWS=500, BINDSIZE=20000000, READSIZE=20000000, ERRORS=0)
> LOAD DATA
> CHARACTERSET AL32UTF8
> INFILE '/opt/oracle/dati/pasutijumi_xml.dat'
> APPEND
> INTO TABLE PASUTIJUMI_XML_SL
> FIELDS TERMINATED BY '|'
> ( ID      INTEGER EXTERNAL,
>   IEVADE  CONSTANT 'sqlldr',
>   DOK     CHAR(20000) )
> ```
> `sqlldr userid=DRAUGS/***@//localhost/FREEPDB1 control=pasutijumi_xml.ctl log=sqlldr_pasutijumi_xml.log`
>
> | Ievade (Docker vide, 5000 pasūtījumu) | XML | JSON | XML / JSON |
> |---|---|---|---|
> | SQL*Loader (Elapsed time no žurnāla) | 2,68 s | 0,25 s | 10,7× |
> | Teksts ar konstruktoru (bez ģenerēšanas laika) | 1,27 s | 0,21 s | 6,0× |
>
> Abos formātos ielādētas visas 5000 rindas (0 noraidītu). Pēc ielādes salīdzināju katru dokumentu ar
> 6.2. nodaļā ievadīto (XMLSerialize / JSON_SERIALIZE pēc ID) – atšķirību nav (0 un 0).
> SQL*Loader ir lēnāks par PL/SQL ievadi, jo katrs dokuments tiek pārsūtīts no klienta, bet attiecība
> XML/JSON ir tāda pati kā citos ievades veidos – XML parsēšana un pārbaude pret XSD ir dārgāka.

(Teksta rindas skaitļi: 04_ievade.log – XML 2199 − 930 ms, JSON 1175 − 963 ms; SQL*Loader – sqlldr_pasutijumi_*.log.)

## 4. 15. nodaļa – jauna apakšnodaļa 15.2 (rezultātu atkārtojamība)

> **15.2. Rezultātu atkārtojamība otrā vidē**
>
> Tos pašus mērījumus (09_merijumi.sql) izpildīju Docker vidē. Tabulā – 5 atkārtojumu vidējais un
> mediāna; visi atsevišķie mērījumi ir protokolā rezultati/15_kopsavilkums.txt.
>
> | Pāris | XML vid., ms | JSON vid., ms | XML/JSON (vid.) | XML med., ms | JSON med., ms | XML/JSON (med.) | FreeSQL XML/JSON |
> |---|---|---|---|---|---|---|---|
> | T1/JT1 | 3,28 | 0,99 | 3,3× | 1,51 | 0,62 | 2,4× | 3,8× |
> | T2/JT2 | 2784,51 | 528,35 | 5,3× | 2787,57 | 526,05 | 5,3× | 5,8× |
> | Q1/JQ1 | 28,58 | 5,84 | 4,9× | 22,99 | 4,87 | 4,7× | 5,4× |
> | Q2/JQ2 | 48,49 | 8,84 | 5,5× | 40,52 | 8,11 | 5,0× | 6,1× |
> | C1/JC1 | 22,95 | 5,07 | 4,5× | 22,63 | 4,48 | 5,1× | 4,5× |
> | C2/JC2 | 13,88 | 6,00 | 2,3× | 13,55 | 5,76 | 2,4× | 2,7× |
>
> Absolūtie laiki ir mazāki (ātrāks dators), bet secība ir tāda pati: JSON ātrāks visos sešos pāros,
> lielākā atšķirība – Q2, T2, Q1, mazākā – C2. Arī T2 izpildes plāns ir tāds pats (MERGE JOIN CARTESIAN,
> optimizatora novērtējums 4087G rindu). Rindu skaits visos pāros sakrīt, T un C pāriem sakrīt arī
> kontrolsumma.
>
> Piezīme par metodi: 5 atkārtojumu pirmajā (2. izpilde kopā) laiks vēl ir paaugstināts (piem., T1:
> 10,6 ms, pēc tam ~1,5 ms), tāpēc vidējais ir lielāks par mediānu. Mediāna šo ietekmi izslēdz.

## 5. 15.1. tabula – pievienot visus mērījumus

Pēc 15.1. tabulas ielikt tabulu ar visiem FreeSQL mērījumiem (no FreeSQL DBMS Output, rindas `#;KODS;NR;MS;…`).
Ja FreeSQL izvade nav saglabāta – ielikt Docker vides visus mērījumus no `rezultati/15_kopsavilkums.txt`
(ar norādi, ka tie ir no otrās vides). Teikumu „Pēc pirmajām divām izpildēm laiki nostabilizējās…”
atstāt tikai tad, ja to rāda tabula.

## 6. 16.2. nodaļa un 4. secinājums – viena metrika

Tagad: „XMLIndex C1 vaicājumu paātrināja ~3 reizes” (31,5 → 9,5 ms) – bet 9,5 ms ir 2.–5. izpilde,
pārējā darbā izmantots 5 izpilžu vidējais (31,5 → 15,0 ms = 2,1×). Aizstāt ar:

> XMLIndex C1 vaicājumu paātrināja 2,1 reizes pēc 5 izpilžu vidējā (31,5 → 15,0 ms) un ~3 reizes,
> ja neņem vērā pirmās izpildes pēc indeksa izveides (~9,5 ms). Docker vidē rezultāts līdzīgs:
> vidējais 22,95 → 10,26 ms (2,2×), mediāna 22,63 → 7,07 ms (3,2×).

Un teikumu „Pat ar XMLIndex XML C1 (9,5 ms) bija lēnāks par JSON bez indeksa (7,0 ms)” – salīdzināt
vienādas metrikas: „ar indeksu 15,0 ms (vid.) pret JSON bez indeksa 7,0 ms (vid.)”.
4. secinājumā „(C1 ~3 reizes)” → „(C1 2–3 reizes)”.

## 7. 6.3. nodaļa – kļūdu ziņojumi

Docker vidē apstiprināts (06_shemu_parbaude.log): nepareizs statuss XML – ORA-64464 + LSX-00290,
datums aiz klients – ORA-64464 + LSX-00213, JSON statuss – ORA-40875, JSON ar mainītu lauku secību –
„1 row created”. Tabulu var atstāt; pievienot atsauci uz skriptu 06_shemu_parbaude.sql (H pielikums).

## 8. Dokumentu izmērs (15. nod. un 17. nod. tabula)

Atskaitē: „vidēji 578 B pret 415 B”. Skripts 12_izmeri.sql (UTF-8 baiti, ģeneratora izvade bez
`<?xml …?>` deklarācijas) dod **514 B (XML) un 422 B (JSON)**. Glabāšanā (avg_row_len) – 271 B un 474 B,
tabulu segmenti 2048 KB un 3072 KB (+ 320 KB LOB katrai) – tas sakrīt ar atskaiti. Pārbaudīt, kā tika
iegūts 578/415; ja nevar pamatot – ierakstīt 514/422 un „1,7 reizes” (474/271) vai atstāt 1,8 ar
FreeSQL vērtību 489 B.

## 9. Sīkumi

* 12. nod.: „…<cena valuta="EUR">160.32</cena> – par objektu {"summa":160.32,"valuta":"EUR"}” →
  „…par objektu "cena": {"summa": 160.32, "valuta": "EUR"}”.
* 1. secinājums: „Iemesls ir formātos: …” → „Viens no iemesliem ir formātos: …” (16.1. nod. pats
  parāda, ka T2 lēnums ir izpildes plāna, nevis formāta dēļ).
* Saturā pievienot lappušu numurus.
* Pielikumos pievienot **H pielikums. Papildu skripti otrajai videi**: 06_shemu_parbaude.sql,
  11_izpildes_plani.sql, 12_izmeri.sql, 13_sqlldr_tabulas.sql, 13b_datu_faili.sql,
  pasutijumi_xml.ctl, pasutijumi_json.ctl, 14_sqlldr_parbaude.sql.
* Arhīvā mape `xml/` pārdēvēta par `dokumenti/` (tajā ir arī JSON faili).
