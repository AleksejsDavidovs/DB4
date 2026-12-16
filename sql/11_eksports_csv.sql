-- 11. Rezultātu eksports CSV formātā (atskaites ģenerēšanai)
set markup csv on quote on
set feedback off echo off verify off heading on pagesize 50000 linesize 32767 trimspool on
set termout off
spool /opt/oracle/rezultati/merijumi.csv
select KODS, VALODA, FUNKCIJA, MERIJUMA_NR, RINDAS, LAIKS_MS, CPU_MS, LOGISKIE_LASIJUMI
  from ATRDARBIBAS_MERIJUMI order by ID;
spool off
spool /opt/oracle/rezultati/kopsavilkums.csv
select * from ATRDARBIBAS_KOPSAVILKUMS order by KODS;
spool off
spool /opt/oracle/rezultati/ielades_laiki.csv
select * from IELADES_LAIKI order by TABULA;
spool off
spool /opt/oracle/rezultati/izmeri.csv
select coalesce(l.table_name, s.segment_name) TABULA,
       round(sum(s.bytes) / 1048576, 2) KOPA_MB
  from user_segments s
  left join user_lobs l on l.segment_name = s.segment_name or l.index_name = s.segment_name
 where coalesce(l.table_name, s.segment_name) in
       ('VIESNICAS_XML','REZERVACIJAS_XML','VIESNICAS_JSON','REZERVACIJAS_JSON')
 group by coalesce(l.table_name, s.segment_name) order by 1;
spool off
exit
