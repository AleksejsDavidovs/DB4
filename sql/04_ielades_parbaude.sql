-- =====================================================================
-- 04. Ielādes rezultātu pārbaude, ielādes laiki un aizņemtā vieta
--     Parametri: &1..&4 - SQL*Loader izpildes laiki sekundēs (mēra run_all.sh)
--                &5..&8 - SQL*Loader ielādēto rindu skaits
-- =====================================================================
set echo on
set verify off
set linesize 200 pagesize 200
column TABULA format a20
column FORMATS format a6
column METODE format a12
column SEGMENTS format a30
whenever sqlerror continue

select count(*) VIESNICAS_XML from VIESNICAS_XML;
select count(*) VIESNICAS_JSON from VIESNICAS_JSON;
select IELADES_VEIDS, count(*) REZERVACIJAS_XML from REZERVACIJAS_XML group by IELADES_VEIDS order by 1;
select IELADES_VEIDS, count(*) REZERVACIJAS_JSON from REZERVACIJAS_JSON group by IELADES_VEIDS order by 1;

begin
  execute immediate 'drop table IELADES_LAIKI purge';
exception when others then null;
end;
/
create table IELADES_LAIKI (
  FORMATS  varchar2(6),
  TABULA   varchar2(20),
  METODE   varchar2(12),
  RINDAS   number,
  LAIKS_S  number(10,3));

insert into IELADES_LAIKI values ('XML',  'VIESNICAS_XML',     'SQL*Loader', &5, &1);
insert into IELADES_LAIKI values ('XML',  'REZERVACIJAS_XML',  'SQL*Loader', &6, &2);
insert into IELADES_LAIKI values ('JSON', 'VIESNICAS_JSON',    'SQL*Loader', &7, &3);
insert into IELADES_LAIKI values ('JSON', 'REZERVACIJAS_JSON', 'SQL*Loader', &8, &4);
commit;
select FORMATS, TABULA, METODE, RINDAS, LAIKS_S,
       round(RINDAS / nullif(LAIKS_S, 0)) RINDAS_SEKUNDE
  from IELADES_LAIKI order by TABULA;

-- Statistikas savākšana optimizētājam
begin
  for t in (select table_name from user_tables
             where table_name in ('VIESNICAS_XML','REZERVACIJAS_XML','VIESNICAS_JSON','REZERVACIJAS_JSON')) loop
    dbms_stats.gather_table_stats(user, t.table_name);
  end loop;
end;
/

-- Aizņemtā vieta: tabulas segments + LOB segments (dokumentu glabātuve)
select coalesce(l.table_name, s.segment_name) TABULA,
       round(sum(case when s.segment_type like 'LOB%' then 0 else s.bytes end) / 1048576, 2) TABULA_MB,
       round(sum(case when s.segment_type = 'LOBSEGMENT' then s.bytes else 0 end) / 1048576, 2) LOB_MB,
       round(sum(s.bytes) / 1048576, 2) KOPA_MB
  from user_segments s
  left join user_lobs l on l.segment_name = s.segment_name or l.index_name = s.segment_name
 where coalesce(l.table_name, s.segment_name) in
       ('VIESNICAS_XML','REZERVACIJAS_XML','VIESNICAS_JSON','REZERVACIJAS_JSON')
 group by coalesce(l.table_name, s.segment_name)
 order by 1;

-- Vidējais dokumenta izmērs glabātuvē (baiti)
select 'REZERVACIJAS_XML' TABULA, round(avg(dbms_lob.getlength(XMLSerialize(DOCUMENT DOKUMENTS AS CLOB)))) TEKSTA_GARUMS
  from REZERVACIJAS_XML
union all
select 'REZERVACIJAS_JSON', round(avg(dbms_lob.getlength(json_serialize(DOKUMENTS returning clob))))
  from REZERVACIJAS_JSON;
exit
