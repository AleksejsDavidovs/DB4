-- SQL*Loader vadības fails: viesnīcu XML dokumentu ielāde XMLType objektu tabulā
-- Katrs datu faila ieraksts (rinda) satur vienu pilnu XML dokumentu.
OPTIONS (ROWS=100, BINDSIZE=20000000, READSIZE=20000000, ERRORS=0)
LOAD DATA
CHARACTERSET AL32UTF8
INFILE '/opt/oracle/xml_dati/viesnicas_xml.dat'
APPEND
INTO TABLE VIESNICAS_XML
XMLTYPE (XMLDATA)
FIELDS TERMINATED BY '|'
(
  XMLDATA CHAR(200000)
)
