-- SQL*Loader vadības fails: viesnīcu JSON dokumentu ielāde tabulā ar JSON tipa kolonu
-- Ieraksta formāts: ID|{"id":...}
OPTIONS (ROWS=100, BINDSIZE=20000000, READSIZE=20000000, ERRORS=0)
LOAD DATA
CHARACTERSET AL32UTF8
INFILE '/opt/oracle/xml_dati/viesnicas_json.dat'
APPEND
INTO TABLE VIESNICAS_JSON
FIELDS TERMINATED BY '|'
(
  ID         CHAR(10),
  DOKUMENTS  CHAR(200000)
)
