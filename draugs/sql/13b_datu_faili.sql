-- 13b_datu_faili.sql : SQL*Loader datu failu izveide no tā paša ģeneratora DATI (tie paši 5000 pasūtījumi).
-- Katrā rindā: ID|dokuments (dokuments ir vienā rindā, simbols | tajā neparādās).
set echo off feedback off heading off pagesize 0 termout off trimspool on
set linesize 32767 long 100000 longchunksize 32767
spool /opt/oracle/dati/pasutijumi_xml.dat
select level || '|' || DATI.PASUTIJUMS_XML(level) from dual connect by level <= 5000;
spool off
spool /opt/oracle/dati/pasutijumi_json.dat
select level || '|' || DATI.PASUTIJUMS_JSON(level) from dual connect by level <= 5000;
spool off
