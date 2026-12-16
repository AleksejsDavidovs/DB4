-- =====================================================================
-- 08. Analogie JSON vaicājumi: JSON_TABLE, JSON_QUERY/JSON_OBJECT, JSON_VALUE (12. uzdevums)
-- Ģenerēts ar scripts/queries.py. Katram vaicājumam izvadīts rindu skaits
-- un pirmās 8 rezultāta rindas; laiks (set timing) ir viena izpilde.
-- =====================================================================
set echo on
set define off
set sqlblanklines on
set linesize 250 pagesize 200 long 4000 longchunksize 4000
set trimspool on tab off
set timing on
whenever sqlerror continue

column NOSAUKUMS format a22
column PILSETA format a12
column TIPS format a12
column KOPSAVILKUMS format a200
column REZULTATS format a200
column EPASTS format a28
column VALSTS format a16
column ID format a8

prompt ===== T1 (JSON_TABLE): 4-5 zvaigžņu viesnīcu numuri ar cenu virs 150 EUR (ligzdota kolekcija) =====
select count(*) RINDU_SKAITS from (
select j.nosaukums, j.pilseta, j.zvaigznes, j.nr, j.tips, j.cena
  from VIESNICAS_JSON x,
       JSON_TABLE(x.DOKUMENTS, '$'
         COLUMNS (nosaukums varchar2(60) PATH '$.nosaukums',
                  pilseta   varchar2(30) PATH '$.adrese.pilseta',
                  zvaigznes number(1)    PATH '$.zvaigznes',
                  NESTED PATH '$.numuri[*]'
                    COLUMNS (nr   number(4)    PATH '$.nr',
                             tips varchar2(20) PATH '$.tips',
                             cena number(8,2)  PATH '$.cena'))) j
 where j.zvaigznes >= 4
   and j.cena > 150
 order by j.cena desc, j.nosaukums, j.nr
);
select * from (
select j.nosaukums, j.pilseta, j.zvaigznes, j.nr, j.tips, j.cena
  from VIESNICAS_JSON x,
       JSON_TABLE(x.DOKUMENTS, '$'
         COLUMNS (nosaukums varchar2(60) PATH '$.nosaukums',
                  pilseta   varchar2(30) PATH '$.adrese.pilseta',
                  zvaigznes number(1)    PATH '$.zvaigznes',
                  NESTED PATH '$.numuri[*]'
                    COLUMNS (nr   number(4)    PATH '$.nr',
                             tips varchar2(20) PATH '$.tips',
                             cena number(8,2)  PATH '$.cena'))) j
 where j.zvaigznes >= 4
   and j.cena > 150
 order by j.cena desc, j.nosaukums, j.nr
) fetch first 8 rows only;

prompt ===== T2 (JSON_TABLE): Apstiprināto rezervāciju ieņēmumi pa pilsētām (divu dokumentu tabulu savienojums) =====
select count(*) RINDU_SKAITS from (
select v.pilseta, count(*) rezervaciju_skaits, sum(r.summa) kopsumma,
       round(avg(r.naktis), 2) vid_naktis
  from REZERVACIJAS_JSON rj,
       JSON_TABLE(rj.DOKUMENTS, '$'
         COLUMNS (viesnica_id varchar2(10) PATH '$.viesnica_id',
                  statuss     varchar2(20) PATH '$.statuss',
                  naktis      number(3)    PATH '$.periods.naktis',
                  summa       number(10,2) PATH '$.summa')) r,
       VIESNICAS_JSON vj,
       JSON_TABLE(vj.DOKUMENTS, '$'
         COLUMNS (id      varchar2(10) PATH '$.id',
                  pilseta varchar2(30) PATH '$.adrese.pilseta')) v
 where r.viesnica_id = v.id
   and r.statuss = 'apstiprināta'
 group by v.pilseta
 order by kopsumma desc
);
select * from (
select v.pilseta, count(*) rezervaciju_skaits, sum(r.summa) kopsumma,
       round(avg(r.naktis), 2) vid_naktis
  from REZERVACIJAS_JSON rj,
       JSON_TABLE(rj.DOKUMENTS, '$'
         COLUMNS (viesnica_id varchar2(10) PATH '$.viesnica_id',
                  statuss     varchar2(20) PATH '$.statuss',
                  naktis      number(3)    PATH '$.periods.naktis',
                  summa       number(10,2) PATH '$.summa')) r,
       VIESNICAS_JSON vj,
       JSON_TABLE(vj.DOKUMENTS, '$'
         COLUMNS (id      varchar2(10) PATH '$.id',
                  pilseta varchar2(30) PATH '$.adrese.pilseta')) v
 where r.viesnica_id = v.id
   and r.statuss = 'apstiprināta'
 group by v.pilseta
 order by kopsumma desc
) fetch first 8 rows only;

prompt ===== Q1 (JSON_OBJECT + JSON_TABLE): Jauna kopsavilkuma dokumenta konstruēšana katrai viesnīcai (agregāti dokumenta iekšienē) =====
select count(*) RINDU_SKAITS from (
select JSON_OBJECT(
         'id'            VALUE j.id,
         'pilseta'       VALUE j.pilseta,
         'nosaukums'     VALUE j.nosaukums,
         'numuru_skaits' VALUE count(*),
         'min_cena'      VALUE min(j.cena),
         'max_cena'      VALUE max(j.cena)
         RETURNING CLOB) kopsavilkums
  from VIESNICAS_JSON x,
       JSON_TABLE(x.DOKUMENTS, '$'
         COLUMNS (id        varchar2(10) PATH '$.id',
                  pilseta   varchar2(30) PATH '$.adrese.pilseta',
                  nosaukums varchar2(60) PATH '$.nosaukums',
                  NESTED PATH '$.numuri[*]' COLUMNS (cena number(8,2) PATH '$.cena'))) j
 group by x.ID, j.id, j.pilseta, j.nosaukums
);
select * from (
select JSON_OBJECT(
         'id'            VALUE j.id,
         'pilseta'       VALUE j.pilseta,
         'nosaukums'     VALUE j.nosaukums,
         'numuru_skaits' VALUE count(*),
         'min_cena'      VALUE min(j.cena),
         'max_cena'      VALUE max(j.cena)
         RETURNING CLOB) kopsavilkums
  from VIESNICAS_JSON x,
       JSON_TABLE(x.DOKUMENTS, '$'
         COLUMNS (id        varchar2(10) PATH '$.id',
                  pilseta   varchar2(30) PATH '$.adrese.pilseta',
                  nosaukums varchar2(60) PATH '$.nosaukums',
                  NESTED PATH '$.numuri[*]' COLUMNS (cena number(8,2) PATH '$.cena'))) j
 group by x.ID, j.id, j.pilseta, j.nosaukums
) fetch first 8 rows only;

prompt ===== Q2 (JSON_QUERY + JSON_EXISTS): Ārvalstu klientu apstiprinātās rezervācijas ar SPA: dokumenta fragmenta izgūšana =====
select count(*) RINDU_SKAITS from (
select JSON_OBJECT(
         'id'       VALUE json_value(rj.DOKUMENTS, '$.id'),
         'viesnica' VALUE json_value(rj.DOKUMENTS, '$.viesnica_id'),
         'uzvards'  VALUE json_value(rj.DOKUMENTS, '$.klients.uzvards'),
         'valsts'   VALUE json_value(rj.DOKUMENTS, '$.klients.valsts'),
         'spa'      VALUE json_query(rj.DOKUMENTS, '$.pakalpojumi[*]?(@.kods == "SPA")') FORMAT JSON,
         'summa'    VALUE json_value(rj.DOKUMENTS, '$.summa' RETURNING number)
         RETURNING CLOB) rezultats
  from REZERVACIJAS_JSON rj
 where JSON_EXISTS(rj.DOKUMENTS,
         '$?(@.statuss == "apstiprināta" && @.klients.valsts != "Latvija"
             && @.pakalpojumi[*].kods == "SPA")')
);
select * from (
select JSON_OBJECT(
         'id'       VALUE json_value(rj.DOKUMENTS, '$.id'),
         'viesnica' VALUE json_value(rj.DOKUMENTS, '$.viesnica_id'),
         'uzvards'  VALUE json_value(rj.DOKUMENTS, '$.klients.uzvards'),
         'valsts'   VALUE json_value(rj.DOKUMENTS, '$.klients.valsts'),
         'spa'      VALUE json_query(rj.DOKUMENTS, '$.pakalpojumi[*]?(@.kods == "SPA")') FORMAT JSON,
         'summa'    VALUE json_value(rj.DOKUMENTS, '$.summa' RETURNING number)
         RETURNING CLOB) rezultats
  from REZERVACIJAS_JSON rj
 where JSON_EXISTS(rj.DOKUMENTS,
         '$?(@.statuss == "apstiprināta" && @.klients.valsts != "Latvija"
             && @.pakalpojumi[*].kods == "SPA")')
) fetch first 8 rows only;

prompt ===== C1 (JSON_VALUE): Latvijas 5 zvaigžņu viesnīcu skalāro vērtību izgūšana un filtrēšana =====
select count(*) RINDU_SKAITS from (
select json_value(x.DOKUMENTS, '$.id' RETURNING varchar2(10)) id,
       json_value(x.DOKUMENTS, '$.nosaukums' RETURNING varchar2(60)) nosaukums,
       json_value(x.DOKUMENTS, '$.adrese.pilseta' RETURNING varchar2(30)) pilseta,
       json_value(x.DOKUMENTS, '$.kontakti.epasts' RETURNING varchar2(60)) epasts
  from VIESNICAS_JSON x
 where json_value(x.DOKUMENTS, '$.zvaigznes' RETURNING number) = 5
   and json_value(x.DOKUMENTS, '$.adrese.valsts' RETURNING varchar2(30)) = 'Latvija'
 order by pilseta, nosaukums
);
select * from (
select json_value(x.DOKUMENTS, '$.id' RETURNING varchar2(10)) id,
       json_value(x.DOKUMENTS, '$.nosaukums' RETURNING varchar2(60)) nosaukums,
       json_value(x.DOKUMENTS, '$.adrese.pilseta' RETURNING varchar2(30)) pilseta,
       json_value(x.DOKUMENTS, '$.kontakti.epasts' RETURNING varchar2(60)) epasts
  from VIESNICAS_JSON x
 where json_value(x.DOKUMENTS, '$.zvaigznes' RETURNING number) = 5
   and json_value(x.DOKUMENTS, '$.adrese.valsts' RETURNING varchar2(30)) = 'Latvija'
 order by pilseta, nosaukums
) fetch first 8 rows only;

prompt ===== C2 (JSON_VALUE): Apstiprināto rezervāciju agregācija pa klientu valstīm (visi 30 000 dokumenti) =====
select count(*) RINDU_SKAITS from (
select json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30)) valsts,
       count(*) skaits,
       sum(json_value(rj.DOKUMENTS, '$.summa' RETURNING number(12,2))) kopsumma,
       round(avg(json_value(rj.DOKUMENTS, '$.periods.naktis' RETURNING number)), 2) vid_naktis
  from REZERVACIJAS_JSON rj
 where json_value(rj.DOKUMENTS, '$.statuss' RETURNING varchar2(20)) = 'apstiprināta'
 group by json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30))
 order by kopsumma desc
);
select * from (
select json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30)) valsts,
       count(*) skaits,
       sum(json_value(rj.DOKUMENTS, '$.summa' RETURNING number(12,2))) kopsumma,
       round(avg(json_value(rj.DOKUMENTS, '$.periods.naktis' RETURNING number)), 2) vid_naktis
  from REZERVACIJAS_JSON rj
 where json_value(rj.DOKUMENTS, '$.statuss' RETURNING varchar2(20)) = 'apstiprināta'
 group by json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30))
 order by kopsumma desc
) fetch first 8 rows only;

exit
