-- 12_izmeri.sql : dokumentu izmērs teksta formā un aizņemtā vieta datu bāzē (15. nodaļa)
-- 1) Vidējais pasūtījuma dokumenta garums tekstā (baiti UTF-8), visi 5000 dokumenti
select round(avg(utl_raw.length(utl_i18n.string_to_raw(dbms_lob.substr(DATI.PASUTIJUMS_XML(level), 4000, 1), 'AL32UTF8')))) xml_teksts_b,
       round(avg(utl_raw.length(utl_i18n.string_to_raw(dbms_lob.substr(DATI.PASUTIJUMS_JSON(level), 4000, 1), 'AL32UTF8')))) json_teksts_b
from dual connect by level <= 5000;

-- 2) Segmenti: tabula + tās LOB segmenti (binārais XML un OSON glabājas LOB segmentos)
column tabula format a20
select t.table_name tabula,
       round(sum(s.bytes) / 1024) kopa_kb,
       round(sum(case when s.segment_type like 'LOB%' then s.bytes end) / 1024) lob_kb
from (select table_name from user_tables union all select table_name from user_object_tables) t
join user_segments s
  on s.segment_name = t.table_name
  or s.segment_name in (select l.segment_name from user_lobs l where l.table_name = t.table_name)
  or s.segment_name in (select l.index_name   from user_lobs l where l.table_name = t.table_name)
where t.table_name in ('PRODUKTI_XML','PASUTIJUMI_XML','PRODUKTI_JSON','PASUTIJUMI_JSON')
group by t.table_name
order by t.table_name;

-- 3) Vidējais rindas garums pēc optimizētāja statistikas
select table_name tabula, num_rows, avg_row_len
from (select table_name, num_rows, avg_row_len from user_tables
      union all
      select table_name, num_rows, avg_row_len from user_object_tables)
where table_name in ('PRODUKTI_XML','PASUTIJUMI_XML','PRODUKTI_JSON','PASUTIJUMI_JSON')
order by table_name;
