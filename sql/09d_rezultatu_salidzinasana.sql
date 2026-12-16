-- 09d. Pārbaude, ka XML un JSON vaicājumi atgriež identiskus rezultātus
-- (simetriskā starpība: (XML MINUS JSON) UNION ALL (JSON MINUS XML))
set echo on
set define off
set sqlblanklines on
set linesize 200 pagesize 100
whenever sqlerror continue

prompt ===== T1 =====
with x as (
select v.nosaukums, v.pilseta, v.zvaigznes, n.nr, n.tips, n.cena
  from VIESNICAS_XML x,
       XMLTable('/viesnica' PASSING x.OBJECT_VALUE
         COLUMNS nosaukums varchar2(60) PATH 'nosaukums',
                 pilseta   varchar2(30) PATH 'adrese/pilseta',
                 zvaigznes number(1)    PATH '@zvaigznes',
                 numuri    XMLType      PATH 'numuri') v,
       XMLTable('/numuri/numurs' PASSING v.numuri
         COLUMNS nr   number(4)    PATH '@nr',
                 tips varchar2(20) PATH '@tips',
                 cena number(8,2)  PATH 'cena') n
 where v.zvaigznes >= 4
   and n.cena > 150

), j as (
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

)
select 'T1' KODS, (select count(*) from x) XML_RINDAS, (select count(*) from j) JSON_RINDAS,
       (select count(*) from (select * from x minus select * from j)) + (select count(*) from (select * from j minus select * from x)) ATSKIRIBAS
  from dual;

prompt ===== T2 =====
with x as (
select v.pilseta, count(*) rezervaciju_skaits, sum(r.summa) kopsumma,
       round(avg(r.naktis), 2) vid_naktis
  from REZERVACIJAS_XML rx,
       XMLTable('/rezervacija' PASSING rx.DOKUMENTS
         COLUMNS viesnica_id varchar2(10)  PATH 'viesnica_id',
                 statuss     varchar2(20)  PATH '@statuss',
                 naktis      number(3)     PATH 'periods/naktis',
                 summa       number(10,2)  PATH 'summa') r,
       VIESNICAS_XML vx,
       XMLTable('/viesnica' PASSING vx.OBJECT_VALUE
         COLUMNS id      varchar2(10) PATH '@id',
                 pilseta varchar2(30) PATH 'adrese/pilseta') v
 where r.viesnica_id = v.id
   and r.statuss = 'apstiprināta'
 group by v.pilseta

), j as (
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

)
select 'T2' KODS, (select count(*) from x) XML_RINDAS, (select count(*) from j) JSON_RINDAS,
       (select count(*) from (select * from x minus select * from j)) + (select count(*) from (select * from j minus select * from x)) ATSKIRIBAS
  from dual;

prompt ===== C1 =====
with x as (
select XMLCast(XMLQuery('/viesnica/@id' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(10)) id,
       XMLCast(XMLQuery('/viesnica/nosaukums' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) nosaukums,
       XMLCast(XMLQuery('/viesnica/adrese/pilseta' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) pilseta,
       XMLCast(XMLQuery('/viesnica/kontakti/epasts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) epasts
  from VIESNICAS_XML x
 where XMLCast(XMLQuery('/viesnica/@zvaigznes' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS number) = 5
   and XMLCast(XMLQuery('/viesnica/adrese/valsts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) = 'Latvija'

), j as (
select json_value(x.DOKUMENTS, '$.id' RETURNING varchar2(10)) id,
       json_value(x.DOKUMENTS, '$.nosaukums' RETURNING varchar2(60)) nosaukums,
       json_value(x.DOKUMENTS, '$.adrese.pilseta' RETURNING varchar2(30)) pilseta,
       json_value(x.DOKUMENTS, '$.kontakti.epasts' RETURNING varchar2(60)) epasts
  from VIESNICAS_JSON x
 where json_value(x.DOKUMENTS, '$.zvaigznes' RETURNING number) = 5
   and json_value(x.DOKUMENTS, '$.adrese.valsts' RETURNING varchar2(30)) = 'Latvija'

)
select 'C1' KODS, (select count(*) from x) XML_RINDAS, (select count(*) from j) JSON_RINDAS,
       (select count(*) from (select * from x minus select * from j)) + (select count(*) from (select * from j minus select * from x)) ATSKIRIBAS
  from dual;

prompt ===== C2 =====
with x as (
select XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30)) valsts,
       count(*) skaits,
       sum(XMLCast(XMLQuery('/rezervacija/summa' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number(12,2))) kopsumma,
       round(avg(XMLCast(XMLQuery('/rezervacija/periods/naktis' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number)), 2) vid_naktis
  from REZERVACIJAS_XML rx
 where XMLCast(XMLQuery('/rezervacija/@statuss' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(20)) = 'apstiprināta'
 group by XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30))

), j as (
select json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30)) valsts,
       count(*) skaits,
       sum(json_value(rj.DOKUMENTS, '$.summa' RETURNING number(12,2))) kopsumma,
       round(avg(json_value(rj.DOKUMENTS, '$.periods.naktis' RETURNING number)), 2) vid_naktis
  from REZERVACIJAS_JSON rj
 where json_value(rj.DOKUMENTS, '$.statuss' RETURNING varchar2(20)) = 'apstiprināta'
 group by json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30))

)
select 'C2' KODS, (select count(*) from x) XML_RINDAS, (select count(*) from j) JSON_RINDAS,
       (select count(*) from (select * from x minus select * from j)) + (select count(*) from (select * from j minus select * from x)) ATSKIRIBAS
  from dual;

exit
