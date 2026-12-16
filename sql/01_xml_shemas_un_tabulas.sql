-- =====================================================================
-- 01. XML shēmu reģistrēšana un XMLType binārās glabāšanas tabulu izveide
--     (3. uzdevums). Tēma: viesnīcu tīkls (viesnīcas un rezervācijas).
-- =====================================================================
set echo on
set define off
set linesize 220 pagesize 200 long 20000 longchunksize 20000
set trimspool on tab off
column SCHEMA_URL format a40
column TABLE_NAME format a22
column XMLSCHEMA format a36
column STORAGE_TYPE format a14
column COLUMN_NAME format a16
column DATA_TYPE format a12
column ELEMENT_NAME format a14
whenever sqlerror continue

-- Iepriekšējās izpildes objektu dzēšana (lai skriptu var izpildīt atkārtoti)
begin
  for t in (select table_name from user_tables
             where table_name in ('VIESNICAS_XML','REZERVACIJAS_XML','XML_FAILI')) loop
    execute immediate 'drop table ' || t.table_name || ' cascade constraints purge';
  end loop;
  for s in (select schema_url from user_xml_schemas) loop
    dbms_xmlschema.deleteSchema(s.schema_url, dbms_xmlschema.DELETE_CASCADE_FORCE);
  end loop;
end;
/

-- ---------------------------------------------------------------------
-- 3.1. XML shēmu reģistrēšana binārajam XML glabāšanas variantam
--      (OPTIONS => DBMS_XMLSCHEMA.REGISTER_BINARYXML)
-- ---------------------------------------------------------------------
begin
  dbms_xmlschema.registerSchema(
    SCHEMAURL => 'http://www.db4.lv/xml/viesnica.xsd',
    SCHEMADOC => bfilename('XML_DIR', 'viesnica.xsd'),
    LOCAL     => TRUE,
    GENTYPES  => FALSE,
    GENTABLES => FALSE,
    CSID      => nls_charset_id('AL32UTF8'),
    OPTIONS   => DBMS_XMLSCHEMA.REGISTER_BINARYXML);
end;
/

begin
  dbms_xmlschema.registerSchema(
    SCHEMAURL => 'http://www.db4.lv/xml/rezervacija.xsd',
    SCHEMADOC => bfilename('XML_DIR', 'rezervacija.xsd'),
    LOCAL     => TRUE,
    GENTYPES  => FALSE,
    GENTABLES => FALSE,
    CSID      => nls_charset_id('AL32UTF8'),
    OPTIONS   => DBMS_XMLSCHEMA.REGISTER_BINARYXML);
end;
/

-- Pārbaude, vai shēmas reģistrētas
select SCHEMA_URL, LOCAL, BINARY, HIER_TYPE
  from USER_XML_SCHEMAS
 order by SCHEMA_URL;

-- ---------------------------------------------------------------------
-- 3.2. 1. tabula: XMLType objektu tabula VIESNICAS_XML
--      (binārā glabāšana, ierobežota ar shēmu viesnica.xsd)
-- ---------------------------------------------------------------------
create table VIESNICAS_XML of XMLType
  XMLTYPE STORE AS SECUREFILE BINARY XML
  XMLSCHEMA "http://www.db4.lv/xml/viesnica.xsd"
  ELEMENT "viesnica"
  DISALLOW NONSCHEMA;

-- ---------------------------------------------------------------------
-- 3.3. 2. tabula: relāciju tabula REZERVACIJAS_XML ar XMLType kolonu
--      (binārā glabāšana, ierobežota ar shēmu rezervacija.xsd)
-- ---------------------------------------------------------------------
create table REZERVACIJAS_XML (
  ID             number        constraint REZ_XML_PK primary key,
  IELADES_VEIDS  varchar2(10)  not null,
  IELADES_LAIKS  timestamp     default systimestamp,
  DOKUMENTS      XMLType       not null)
  XMLTYPE COLUMN DOKUMENTS STORE AS SECUREFILE BINARY XML
  XMLSCHEMA "http://www.db4.lv/xml/rezervacija.xsd"
  ELEMENT "rezervacija";

-- Palīgtabula failu ielādei BLOB veidā (4. uzdevums, BLOB variants)
create table XML_FAILI (
  FAILS   varchar2(60) constraint XML_FAILI_PK primary key,
  SATURS  BLOB);

-- ---------------------------------------------------------------------
-- 3.4. Metadatu izvade no datu vārdnīcas
-- ---------------------------------------------------------------------
select a.TABLE_NAME, a.XMLSCHEMA, a.ELEMENT_NAME, a.STORAGE_TYPE
  from USER_XML_TABLES a
 order by a.TABLE_NAME;

select a.TABLE_NAME, a.COLUMN_NAME, a.XMLSCHEMA, a.ELEMENT_NAME, a.STORAGE_TYPE
  from USER_XML_TAB_COLS a
 order by a.TABLE_NAME;

select a.TABLE_NAME, a.COLUMN_NAME, a.DATA_TYPE
  from USER_TAB_COLUMNS a
 where a.TABLE_NAME in ('VIESNICAS_XML','REZERVACIJAS_XML')
 order by a.TABLE_NAME, a.COLUMN_ID;

select dbms_metadata.get_ddl('TABLE', 'VIESNICAS_XML') DDL from dual;
select dbms_metadata.get_ddl('TABLE', 'REZERVACIJAS_XML') DDL from dual;

exit
