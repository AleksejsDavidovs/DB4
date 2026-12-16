-- =====================================================================
-- 03. Tabulu izveide JSON datu glabāšanai un datu ievade (11. uzdevums)
--     JSON tipa kolonas (Oracle binārais OSON formāts) ar JSON shēmas
--     validāciju (VALIDATE) - analogs XML shēmai.
-- =====================================================================
set echo on
set define off
set linesize 220 pagesize 200 long 20000 longchunksize 20000
set sqlblanklines on
set trimspool on tab off
column TABLE_NAME format a22
column COLUMN_NAME format a16
column DATA_TYPE format a12
column FORMAT format a10
column CONSTRAINT_NAME format a24
whenever sqlerror continue

begin
  for t in (select table_name from user_tables
             where table_name in ('VIESNICAS_JSON','REZERVACIJAS_JSON','JSON_FAILI')) loop
    execute immediate 'drop table ' || t.table_name || ' cascade constraints purge';
  end loop;
end;
/

-- ---------------------------------------------------------------------
-- 11.1. 1. tabula: viesnīcu JSON dokumenti
-- ---------------------------------------------------------------------
create table VIESNICAS_JSON (
  ID         varchar2(10)  constraint VIES_JSON_PK primary key,
  DOKUMENTS  JSON          not null,
  constraint VIES_JSON_SHEMA check (DOKUMENTS is json validate '{"type":"object","properties":{"id":{"type":"string"},"zvaigznes":{"type":"integer","minimum":1,"maximum":5},"nosaukums":{"type":"string"},"adrese":{"type":"object","properties":{"iela":{"type":"string"},"pilseta":{"type":"string"},"pasta_indekss":{"type":"string"},"valsts":{"type":"string"}},"required":["iela","pasta_indekss","pilseta","valsts"]},"kontakti":{"type":"object","properties":{"telefoni":{"type":"array","items":{"type":"object","properties":{"tips":{"type":"string"},"numurs":{"type":"string"}},"required":["numurs","tips"]}},"epasts":{"type":"string"}},"required":["epasts","telefoni"]},"numuri":{"type":"array","items":{"type":"object","properties":{"nr":{"type":"integer"},"tips":{"type":"string","enum":["Ekonomiskais","Standarta","Komforta","Lukss"]},"stavs":{"type":"integer"},"vietas":{"type":"integer"},"cena":{"type":"number"},"valuta":{"type":"string"},"ertibas":{"type":"array","items":{"type":"string"}}},"required":["cena","ertibas","nr","stavs","tips","valuta","vietas"]},"minItems":1},"pakalpojumi":{"type":"array","items":{"type":"object","properties":{"kods":{"type":"string"},"nosaukums":{"type":"string"},"cena":{"type":"number"}},"required":["cena","kods","nosaukums"]}}},"required":["adrese","id","kontakti","nosaukums","numuri","pakalpojumi","zvaigznes"]}'));

-- ---------------------------------------------------------------------
-- 11.2. 2. tabula: rezervāciju JSON dokumenti
-- ---------------------------------------------------------------------
create table REZERVACIJAS_JSON (
  ID             number        constraint REZ_JSON_PK primary key,
  IELADES_VEIDS  varchar2(10)  not null,
  IELADES_LAIKS  timestamp     default systimestamp,
  DOKUMENTS      JSON          not null,
  constraint REZ_JSON_SHEMA check (DOKUMENTS is json validate '{"type":"object","properties":{"id":{"type":"string"},"statuss":{"type":"string","enum":["apstiprināta","gaida","atcelta"]},"viesnica_id":{"type":"string"},"numura_nr":{"type":"integer"},"klients":{"type":"object","properties":{"vards":{"type":"string"},"uzvards":{"type":"string"},"valsts":{"type":"string"},"epasts":{"type":"string"}},"required":["epasts","uzvards","valsts","vards"]},"periods":{"type":"object","properties":{"ierasanas":{"type":"string"},"izbrauksana":{"type":"string"},"naktis":{"type":"integer","minimum":1}},"required":["ierasanas","izbrauksana","naktis"]},"viesu_skaits":{"type":"integer","minimum":1},"pakalpojumi":{"type":"array","items":{"type":"object","properties":{"kods":{"type":"string"},"daudzums":{"type":"integer"},"cena":{"type":"number"}},"required":["cena","daudzums","kods"]}},"summa":{"type":"number"},"valuta":{"type":"string"}},"required":["id","klients","numura_nr","pakalpojumi","periods","statuss","summa","valuta","viesnica_id","viesu_skaits"]}'));

-- Palīgtabula JSON failu ielādei BLOB veidā
create table JSON_FAILI (
  FAILS   varchar2(60) constraint JSON_FAILI_PK primary key,
  SATURS  BLOB);

-- Metadati
select a.TABLE_NAME, a.COLUMN_NAME, a.DATA_TYPE
  from USER_TAB_COLUMNS a
 where a.TABLE_NAME in ('VIESNICAS_JSON','REZERVACIJAS_JSON')
 order by a.TABLE_NAME, a.COLUMN_ID;
select TABLE_NAME, COLUMN_NAME, FORMAT, DATA_TYPE from USER_JSON_COLUMNS order by 1;
select dbms_metadata.get_ddl('TABLE', 'REZERVACIJAS_JSON') DDL from dual;

-- ---------------------------------------------------------------------
-- 11.3a. Tekstveida ievade (JSON dokuments kā teksta literālis)
-- ---------------------------------------------------------------------
insert into VIESNICAS_JSON (ID, DOKUMENTS) values ('V0001', '
{
  "id": "V0001",
  "zvaigznes": 4,
  "nosaukums": "Rīgas Pērle",
  "adrese": {
    "iela": "Brīvības iela 10",
    "pilseta": "Rīga",
    "pasta_indekss": "LV-1010",
    "valsts": "Latvija"
  },
  "kontakti": {
    "telefoni": [
      {
        "tips": "reģistratūra",
        "numurs": "67000001"
      },
      {
        "tips": "rezervācijas",
        "numurs": "67000002"
      }
    ],
    "epasts": "info@rigasperle.lv"
  },
  "numuri": [
    {
      "nr": 101,
      "tips": "Standarta",
      "stavs": 1,
      "vietas": 2,
      "cena": 75.0,
      "valuta": "EUR",
      "ertibas": [
        "TV",
        "Wi-Fi"
      ]
    },
    {
      "nr": 205,
      "tips": "Komforta",
      "stavs": 2,
      "vietas": 2,
      "cena": 110.0,
      "valuta": "EUR",
      "ertibas": [
        "TV",
        "Wi-Fi",
        "Minibārs"
      ]
    },
    {
      "nr": 501,
      "tips": "Lukss",
      "stavs": 5,
      "vietas": 4,
      "cena": 240.0,
      "valuta": "EUR",
      "ertibas": [
        "TV",
        "Wi-Fi",
        "Minibārs",
        "Džakuzi"
      ]
    }
  ],
  "pakalpojumi": [
    {
      "kods": "BRK",
      "nosaukums": "Brokastis",
      "cena": 12.5
    },
    {
      "kods": "SPA",
      "nosaukums": "SPA apmeklējums",
      "cena": 45.0
    },
    {
      "kods": "PRK",
      "nosaukums": "Autostāvvieta",
      "cena": 15.0
    }
  ]
}
');

insert into REZERVACIJAS_JSON (ID, IELADES_VEIDS, DOKUMENTS) values (1, 'TEKSTS', '
{
  "id": "R0000001",
  "statuss": "apstiprināta",
  "viesnica_id": "V0001",
  "numura_nr": 205,
  "klients": {
    "vards": "Anna",
    "uzvards": "Bērziņa",
    "valsts": "Latvija",
    "epasts": "anna.berzina@epasts.lv"
  },
  "periods": {
    "ierasanas": "2026-03-12",
    "izbrauksana": "2026-03-15",
    "naktis": 3
  },
  "viesu_skaits": 2,
  "pakalpojumi": [
    {
      "kods": "BRK",
      "daudzums": 6,
      "cena": 12.5
    },
    {
      "kods": "SPA",
      "daudzums": 2,
      "cena": 45.0
    }
  ],
  "summa": 495.0,
  "valuta": "EUR"
}
');
commit;

-- ---------------------------------------------------------------------
-- 11.3b. Ievade no faila: faila saturs ar BFILE tiek nolasīts CLOB
--        (DBMS_LOB.LOADCLOBFROMFILE) un ievietots JSON kolonā
-- ---------------------------------------------------------------------
create or replace function FAILS_KA_CLOB(p_fails in varchar2) return CLOB is
  v_clob  CLOB;
  v_bfile BFILE := bfilename('XML_DIR', p_fails);
  v_dest  integer := 1;
  v_src   integer := 1;
  v_lang  integer := dbms_lob.default_lang_ctx;
  v_warn  integer;
begin
  dbms_lob.createtemporary(v_clob, true);
  dbms_lob.fileopen(v_bfile, dbms_lob.file_readonly);
  dbms_lob.loadclobfromfile(v_clob, v_bfile, dbms_lob.lobmaxsize, v_dest, v_src,
                            nls_charset_id('AL32UTF8'), v_lang, v_warn);
  dbms_lob.fileclose(v_bfile);
  return v_clob;
end;
/

insert into VIESNICAS_JSON (ID, DOKUMENTS) values ('V0002', JSON(FAILS_KA_CLOB('viesnica2.json')));
insert into REZERVACIJAS_JSON (ID, IELADES_VEIDS, DOKUMENTS)
  values (2, 'BFILE', JSON(FAILS_KA_CLOB('rezervacija2.json')));
commit;

-- ---------------------------------------------------------------------
-- 11.3c. Ievade caur BLOB: fails tiek ielādēts BLOB kolonā,
--        pēc tam no BLOB (UTF-8) tiek izveidota JSON vērtība
-- ---------------------------------------------------------------------
declare
  procedure ieladet(p_fails varchar2) is
    v_blob  BLOB;
    v_bfile BFILE := bfilename('XML_DIR', p_fails);
    v_dest  integer := 1;
    v_src   integer := 1;
  begin
    insert into JSON_FAILI (FAILS, SATURS) values (p_fails, empty_blob()) returning SATURS into v_blob;
    dbms_lob.fileopen(v_bfile, dbms_lob.file_readonly);
    dbms_lob.loadblobfromfile(v_blob, v_bfile, dbms_lob.lobmaxsize, v_dest, v_src);
    dbms_lob.fileclose(v_bfile);
  end;
begin
  ieladet('viesnica3.json');
  ieladet('rezervacija3.json');
  commit;
end;
/

select FAILS, dbms_lob.getlength(SATURS) BAITI from JSON_FAILI order by FAILS;

insert into VIESNICAS_JSON (ID, DOKUMENTS)
  select 'V0003', JSON(SATURS) from JSON_FAILI where FAILS = 'viesnica3.json';
insert into REZERVACIJAS_JSON (ID, IELADES_VEIDS, DOKUMENTS)
  select 3, 'BLOB', JSON(SATURS) from JSON_FAILI where FAILS = 'rezervacija3.json';
commit;

-- JSON shēmas validācijas pārbaude: zvaigznes = 7 (atļauts 1..5) netiek pieņemts
insert into VIESNICAS_JSON (ID, DOKUMENTS) values ('V9999',
  '{"id":"V9999","zvaigznes":7,"nosaukums":"Kļūdaina","adrese":{"iela":"Iela 1","pilseta":"Rīga","pasta_indekss":"LV-1000","valsts":"Latvija"},"kontakti":{"telefoni":[{"tips":"x","numurs":"1"}],"epasts":"a@b.lv"},"numuri":[{"nr":1,"tips":"Standarta","stavs":1,"vietas":1,"cena":1,"valuta":"EUR","ertibas":[]}],"pakalpojumi":[]}');
rollback;

-- Pārbaude
select count(*) VIESNICU_SKAITS from VIESNICAS_JSON;
select IELADES_VEIDS, count(*) SKAITS from REZERVACIJAS_JSON group by IELADES_VEIDS order by 1;
select json_serialize(DOKUMENTS returning clob pretty) VIESNICA from VIESNICAS_JSON where ID = 'V0001';
select ID, IELADES_VEIDS, json_serialize(DOKUMENTS returning clob pretty) REZERVACIJA
  from REZERVACIJAS_JSON where ID <= 3 order by ID;
exit
