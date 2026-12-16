-- =====================================================================
-- 10. Ātrdarbības rezultātu apkopojošā tabula (13. uzdevums)
-- =====================================================================
set echo on
set define off
set linesize 250 pagesize 200
set trimspool on tab off
column XML_FUNKCIJA format a20
column JSON_FUNKCIJA format a24
column ATRAKA format a6
column KODS format a4
whenever sqlerror continue

begin
  execute immediate 'drop table ATRDARBIBAS_KOPSAVILKUMS purge';
exception when others then null;
end;
/

create table ATRDARBIBAS_KOPSAVILKUMS as
select x.KODS,
       x.FUNKCIJA                       XML_FUNKCIJA,
       j.FUNKCIJA                       JSON_FUNKCIJA,
       x.RINDAS                         XML_RINDAS,
       j.RINDAS                         JSON_RINDAS,
       x.MERIJUMI                       MERIJUMU_SKAITS,
       round(x.VID, 2)                  XML_VID_MS,
       round(x.MED, 2)                  XML_MED_MS,
       round(x.MIN_MS, 2)               XML_MIN_MS,
       round(x.MAX_MS, 2)               XML_MAX_MS,
       round(j.VID, 2)                  JSON_VID_MS,
       round(j.MED, 2)                  JSON_MED_MS,
       round(j.MIN_MS, 2)               JSON_MIN_MS,
       round(j.MAX_MS, 2)               JSON_MAX_MS,
       round(x.LR)                      XML_LOG_LASIJUMI,
       round(j.LR)                      JSON_LOG_LASIJUMI,
       round(x.MED / nullif(j.MED, 0), 2) ATTIECIBA_XML_JSON,
       case when x.MED < j.MED then 'XML' else 'JSON' end ATRAKA
  from (select KODS, max(FUNKCIJA) FUNKCIJA, max(RINDAS) RINDAS, count(*) MERIJUMI,
               avg(LAIKS_MS) VID, median(LAIKS_MS) MED, min(LAIKS_MS) MIN_MS, max(LAIKS_MS) MAX_MS,
               avg(LOGISKIE_LASIJUMI) LR
          from ATRDARBIBAS_MERIJUMI where VALODA = 'XML' group by KODS) x
  join (select KODS, max(FUNKCIJA) FUNKCIJA, max(RINDAS) RINDAS,
               avg(LAIKS_MS) VID, median(LAIKS_MS) MED, min(LAIKS_MS) MIN_MS, max(LAIKS_MS) MAX_MS,
               avg(LOGISKIE_LASIJUMI) LR
          from ATRDARBIBAS_MERIJUMI where VALODA = 'JSON' group by KODS) j
    on j.KODS = x.KODS;

select KODS, XML_FUNKCIJA, JSON_FUNKCIJA, XML_RINDAS, JSON_RINDAS,
       XML_MED_MS, JSON_MED_MS, XML_VID_MS, JSON_VID_MS, ATTIECIBA_XML_JSON, ATRAKA
  from ATRDARBIBAS_KOPSAVILKUMS
 order by decode(substr(KODS, 1, 1), 'T', 1, 'Q', 2, 3), KODS;

select KODS, XML_MIN_MS, XML_MAX_MS, JSON_MIN_MS, JSON_MAX_MS, XML_LOG_LASIJUMI, JSON_LOG_LASIJUMI
  from ATRDARBIBAS_KOPSAVILKUMS
 order by decode(substr(KODS, 1, 1), 'T', 1, 'Q', 2, 3), KODS;

-- Kopējais laiks visiem vaicājumiem (mediānu summa)
select round(sum(XML_MED_MS), 1) XML_KOPA_MS, round(sum(JSON_MED_MS), 1) JSON_KOPA_MS
  from ATRDARBIBAS_KOPSAVILKUMS;
exit
