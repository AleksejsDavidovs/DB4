-- =====================================================================
-- 08a. JSON pamata vaicājumi (pēc metodisko materiālu piemēriem):
--      punktu notācija, JSON_VALUE, JSON_QUERY (WRAPPER), JSON_EXISTS,
--      JSON_TABLE; JSON <-> relāciju dati (salīdzinājumam ar 8.-9. uzd.)
-- =====================================================================
set echo on
set define off
set linesize 220 pagesize 200 long 4000 longchunksize 4000
set trimspool on tab off
column NOSAUKUMS format a26
column PILSETA format a12
column ADRESE format a110
column NUMURS2 format a110
column TIPI format a80
column ERTIBAS format a60
column JSON_DOKUMENTS format a200
whenever sqlerror continue

-- Punktu notācija (vienkāršā sintakse)
select v.DOKUMENTS.nosaukums NOSAUKUMS, v.DOKUMENTS.adrese ADRESE
  from VIESNICAS_JSON v where v.ID = 'V0001';
select v.DOKUMENTS.numuri[1] NUMURS2 from VIESNICAS_JSON v where v.ID = 'V0001';
select v.DOKUMENTS.numuri[*].tips TIPI from VIESNICAS_JSON v where v.ID = 'V0001';
select v.DOKUMENTS.numuri.size() NUMURU_SKAITS from VIESNICAS_JSON v where v.ID = 'V0001';

-- JSON_VALUE ar RETURNING
select json_value(DOKUMENTS, '$.nosaukums') NOSAUKUMS,
       json_value(DOKUMENTS, '$.zvaigznes' RETURNING number) ZVAIGZNES,
       json_value(DOKUMENTS, '$.numuri[2].cena' RETURNING number) TRESA_NUMURA_CENA
  from VIESNICAS_JSON where ID = 'V0001';

-- JSON_QUERY ar WRAPPER
select json_query(DOKUMENTS, '$.numuri[*].ertibas[*]' WITH WRAPPER) ERTIBAS
  from VIESNICAS_JSON where ID = 'V0001';
select json_query(DOKUMENTS, '$.numuri[*]?(@.cena > 100).nr' WITH WRAPPER) ERTIBAS
  from VIESNICAS_JSON where ID = 'V0001';

-- JSON_EXISTS ar filtru
select count(*) AR_SPA from VIESNICAS_JSON
 where json_exists(DOKUMENTS, '$.pakalpojumi[*]?(@.kods == "SPA")');
select count(*) RIGA_5_ZVAIGZNES from VIESNICAS_JSON
 where json_exists(DOKUMENTS, '$?(@.zvaigznes == 5 && @.adrese.pilseta == "Rīga")');

-- JSON -> relāciju dati: skats ar JSON_TABLE (analogs 8. uzdevumam)
create or replace view V_NUMURI_JSON_REL as
select j.*
  from VIESNICAS_JSON v,
       JSON_TABLE(v.DOKUMENTS, '$'
         COLUMNS (VIESNICA_ID varchar2(10) PATH '$.id',
                  NESTED PATH '$.numuri[*]'
                    COLUMNS (NR number(4) PATH '$.nr', TIPS varchar2(20) PATH '$.tips',
                             STAVS number(2) PATH '$.stavs', VIETAS number(2) PATH '$.vietas',
                             CENA number(8,2) PATH '$.cena',
                             ERTIBU_SKAITS number(2) PATH '$.ertibas.size()'))) j;
select count(*) NUMURI_NO_JSON from V_NUMURI_JSON_REL;
select * from V_NUMURI_JSON_REL where VIESNICA_ID = 'V0001' order by NR;

-- Pārbaude: XML un JSON transformācijas dod identiskus relāciju datus
select count(*) ATSKIRIGAS_RINDAS from (
  select VIESNICA_ID, NR, TIPS, STAVS, VIETAS, CENA, ERTIBU_SKAITS from V_NUMURI_JSON_REL
  minus
  select VIESNICA_ID, NR, TIPS, STAVS, VIETAS, CENA, ERTIBU_SKAITS from NUMURI_REL);

-- Relāciju dati -> JSON (analogs 9. uzdevumam): JSON_OBJECT, JSON_ARRAYAGG
select json_serialize(
         JSON_OBJECT('id' value v.ID, 'nosaukums' value v.NOSAUKUMS, 'pilseta' value v.PILSETA,
                     'numuri' value (select JSON_ARRAYAGG(
                                              JSON_OBJECT('nr' value n.NR, 'tips' value n.TIPS, 'cena' value n.CENA)
                                              order by n.NR returning clob)
                                       from NUMURI_REL n where n.VIESNICA_ID = v.ID)
                     returning clob)
         returning clob pretty) JSON_DOKUMENTS
  from VIESNICAS_REL v where v.ID = 'V0001';
exit
