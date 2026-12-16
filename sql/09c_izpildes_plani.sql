-- 09c. Izpildes plāni vaicājumu pārim T2 (XML un JSON) un C2
set echo on
set define off
set sqlblanklines on
set linesize 200 pagesize 500
whenever sqlerror continue

prompt ===== T2 XML izpildes plāns =====
explain plan for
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
 order by kopsumma desc;
select plan_table_output from table(dbms_xplan.display(null, null, 'BASIC +PREDICATE +COST +ROWS'));

prompt ===== T2 JSON izpildes plāns =====
explain plan for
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
 order by kopsumma desc;
select plan_table_output from table(dbms_xplan.display(null, null, 'BASIC +PREDICATE +COST +ROWS'));

prompt ===== C2 XML izpildes plāns =====
explain plan for
select XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30)) valsts,
       count(*) skaits,
       sum(XMLCast(XMLQuery('/rezervacija/summa' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number(12,2))) kopsumma,
       round(avg(XMLCast(XMLQuery('/rezervacija/periods/naktis' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number)), 2) vid_naktis
  from REZERVACIJAS_XML rx
 where XMLCast(XMLQuery('/rezervacija/@statuss' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(20)) = 'apstiprināta'
 group by XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30))
 order by kopsumma desc;
select plan_table_output from table(dbms_xplan.display(null, null, 'BASIC +PREDICATE +COST +ROWS'));

prompt ===== C2 JSON izpildes plāns =====
explain plan for
select json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30)) valsts,
       count(*) skaits,
       sum(json_value(rj.DOKUMENTS, '$.summa' RETURNING number(12,2))) kopsumma,
       round(avg(json_value(rj.DOKUMENTS, '$.periods.naktis' RETURNING number)), 2) vid_naktis
  from REZERVACIJAS_JSON rj
 where json_value(rj.DOKUMENTS, '$.statuss' RETURNING varchar2(20)) = 'apstiprināta'
 group by json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30))
 order by kopsumma desc;
select plan_table_output from table(dbms_xplan.display(null, null, 'BASIC +PREDICATE +COST +ROWS'));

exit
