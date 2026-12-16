-- SQL*Loader vadības fails: rezervāciju XML dokumentu ielāde tabulā ar XMLType kolonu
-- Ieraksta formāts: ID|<rezervacija ...>...</rezervacija>
OPTIONS (ROWS=500, BINDSIZE=20000000, READSIZE=20000000, ERRORS=0)
LOAD DATA
CHARACTERSET AL32UTF8
INFILE '/opt/oracle/xml_dati/rezervacijas_xml.dat'
APPEND
INTO TABLE REZERVACIJAS_XML
FIELDS TERMINATED BY '|'
(
  ID             INTEGER EXTERNAL,
  IELADES_VEIDS  CONSTANT 'SQLLDR',
  IELADES_LAIKS  EXPRESSION "SYSTIMESTAMP",
  DOKUMENTS      CHAR(20000)
)
