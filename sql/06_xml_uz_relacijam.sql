-- =====================================================================
-- 06. XML datu izvadīšana relāciju datu veidā (8. uzdevums)
--     XML dokumentu datu transformēšana relāciju tabulās un skatos
-- =====================================================================
set echo on
set define off
set linesize 220 pagesize 200
set trimspool on tab off
column NOSAUKUMS format a22
column PILSETA format a12
column IELA format a22
column EPASTS format a28
column TIPS format a12
column ERTIBA format a16
column VARDS format a10
column UZVARDS format a12
column VALSTS format a14
whenever sqlerror continue

begin
  for t in (select table_name from user_tables
             where table_name in ('VIESNICAS_REL','NUMURI_REL','REZERVACIJAS_REL')) loop
    execute immediate 'drop table ' || t.table_name || ' cascade constraints purge';
  end loop;
end;
/

-- 8.1. Skats: XML dokumentu dati kā relāciju tabula (vienkāršās vērtības)
create or replace view V_VIESNICAS_XML_REL as
select v.*
  from VIESNICAS_XML x,
       XMLTable('/viesnica' PASSING x.OBJECT_VALUE
         COLUMNS ID            varchar2(10) PATH '@id',
                 ZVAIGZNES     number(1)    PATH '@zvaigznes',
                 NOSAUKUMS     varchar2(60) PATH 'nosaukums',
                 IELA          varchar2(60) PATH 'adrese/iela',
                 PILSETA       varchar2(30) PATH 'adrese/pilseta',
                 PASTA_INDEKSS varchar2(10) PATH 'adrese/pasta_indekss',
                 VALSTS        varchar2(30) PATH 'adrese/valsts',
                 EPASTS        varchar2(60) PATH 'kontakti/epasts') v;

describe V_VIESNICAS_XML_REL
select * from V_VIESNICAS_XML_REL where ID <= 'V0005' order by ID;

-- 8.2. Relāciju tabulas izveide no XML datiem (CREATE TABLE ... AS SELECT)
create table VIESNICAS_REL as select * from V_VIESNICAS_XML_REL;
alter table VIESNICAS_REL add constraint VIESNICAS_REL_PK primary key (ID);

-- Ligzdotās kolekcijas (numuri) pārveidošana atsevišķā tabulā ar ārējo atslēgu
create table NUMURI_REL as
select v.ID VIESNICA_ID, n.NR, n.TIPS, n.STAVS, n.VIETAS, n.CENA, n.ERTIBU_SKAITS
  from VIESNICAS_XML x,
       XMLTable('/viesnica' PASSING x.OBJECT_VALUE
         COLUMNS ID varchar2(10) PATH '@id', NUMURI XMLType PATH 'numuri') v,
       XMLTable('/numuri/numurs' PASSING v.NUMURI
         COLUMNS NR            number(4)    PATH '@nr',
                 TIPS          varchar2(20) PATH '@tips',
                 STAVS         number(2)    PATH '@stavs',
                 VIETAS        number(2)    PATH 'vietas',
                 CENA          number(8,2)  PATH 'cena',
                 ERTIBU_SKAITS number(2)    PATH 'count(ertibas/ertiba)') n;
alter table NUMURI_REL add constraint NUMURI_REL_PK primary key (VIESNICA_ID, NR);
alter table NUMURI_REL add constraint NUMURI_REL_FK foreign key (VIESNICA_ID) references VIESNICAS_REL(ID);

create table REZERVACIJAS_REL as
select r.*
  from REZERVACIJAS_XML x,
       XMLTable('/rezervacija' PASSING x.DOKUMENTS
         COLUMNS ID          varchar2(10)  PATH '@id',
                 STATUSS     varchar2(20)  PATH '@statuss',
                 VIESNICA_ID varchar2(10)  PATH 'viesnica_id',
                 NUMURA_NR   number(4)     PATH 'numura_nr',
                 VARDS       varchar2(30)  PATH 'klients/vards',
                 UZVARDS     varchar2(30)  PATH 'klients/uzvards',
                 VALSTS      varchar2(30)  PATH 'klients/valsts',
                 IERASANAS   date          PATH 'periods/ierasanas',
                 IZBRAUKSANA date          PATH 'periods/izbrauksana',
                 NAKTIS      number(3)     PATH 'periods/naktis',
                 VIESU_SKAITS number(2)    PATH 'viesu_skaits',
                 SUMMA       number(10,2)  PATH 'summa') r;

select table_name, num_rows from user_tables where table_name like '%\_REL' escape '\' order by 1;
select count(*) VIESNICAS_REL from VIESNICAS_REL;
select count(*) NUMURI_REL from NUMURI_REL;
select count(*) REZERVACIJAS_REL from REZERVACIJAS_REL;

select * from NUMURI_REL where VIESNICA_ID = 'V0001' order by NR;
select * from REZERVACIJAS_REL where ID in ('R0000001','R0000002','R0000003') order by ID;

-- 8.3. Daudzvērtību elementa (ērtības) izvadīšana rindās: viens numurs -> vairākas rindas
select v.ID, n.NR, e.ERTIBA
  from VIESNICAS_XML x,
       XMLTable('/viesnica' PASSING x.OBJECT_VALUE
         COLUMNS ID varchar2(10) PATH '@id', NUMURI XMLType PATH 'numuri') v,
       XMLTable('/numuri/numurs' PASSING v.NUMURI
         COLUMNS NR number(4) PATH '@nr', ERTIBAS XMLType PATH 'ertibas') n,
       XMLTable('/ertibas/ertiba' PASSING n.ERTIBAS
         COLUMNS ERTIBA varchar2(20) PATH '.') e
 where v.ID = 'V0001'
 order by n.NR, e.ERTIBA;

-- 8.4. Relāciju vaicājums pār iegūtajām tabulām (parasts SQL savienojums)
select v.PILSETA, n.TIPS, count(*) NUMURU_SKAITS, round(avg(n.CENA), 2) VID_CENA
  from VIESNICAS_REL v join NUMURI_REL n on n.VIESNICA_ID = v.ID
 group by v.PILSETA, n.TIPS
 order by v.PILSETA, VID_CENA
 fetch first 12 rows only;
exit
