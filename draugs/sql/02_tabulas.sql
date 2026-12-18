-- 02_tabulas.sql : tabulas XML un JSON dokumentu glabāšanai

-- 1) Objektu tabula: katra rinda ir viens XMLType dokuments (produkts).
--    STORE AS BINARY XML - dokuments glabājas iepriekš parsētā binārā formātā (CSX) LOB segmentā;
--    XMLSCHEMA ... ELEMENT ... - tabula piesaistīta reģistrētai shēmai, ievadot dokumentu tiek pārbaudīts,
--    vai tas atbilst shēmai (elementu secība, obligātie atribūti, datu tipi).
create table PRODUKTI_XML of XMLType
  XMLTYPE STORE AS BINARY XML
  XMLSCHEMA "produkts.xsd" ELEMENT "produkts";

-- 2) Relāciju tabula ar XMLType kolonu (pasūtījums) un parastām kolonām.
create table PASUTIJUMI_XML(
  ID      number(6) primary key,
  IEVADE  varchar2(10),            -- ievades veids (teksts / blob)
  DOK     XMLType)
  XMLTYPE COLUMN DOK STORE AS BINARY XML
  XMLSCHEMA "pasutijums.xsd" ELEMENT "pasutijums";

-- Starptabula datu ievadei no BLOB (XML vai JSON faila saturs baitu veidā)
create table DOK_FAILI(
  NOSAUKUMS varchar2(40) primary key,
  SATURS    BLOB);

-- 3) JSON tabulas. Tips JSON glabā dokumentu Oracle binārajā formātā OSON.
--    VALIDATE '<JSON shēma>' - ievadot dokumentu tiek pārbaudīta atbilstība JSON shēmai.
create table PRODUKTI_JSON(
  KODS  varchar2(5) primary key,
  DOK   JSON VALIDATE '{"type":"object","properties":{"kods":{"type":"string"},"aktivs":{"type":"boolean"},"nosaukums":{"type":"string"},"kategorija":{"type":"string"},"razotajs":{"type":"object","properties":{"nosaukums":{"type":"string"},"valsts":{"type":"string"}},"required":["nosaukums","valsts"]},"cena":{"type":"object","properties":{"summa":{"type":"number"},"valuta":{"type":"string"}},"required":["summa","valuta"]},"noliktava":{"type":"array","items":{"type":"object","properties":{"vieta":{"type":"string"},"atlikums":{"type":"integer"}},"required":["atlikums","vieta"]},"minItems":1},"ipasibas":{"type":"array","items":{"type":"object","properties":{"nosaukums":{"type":"string"},"vertiba":{"type":"string"}},"required":["nosaukums","vertiba"]}}},"required":["aktivs","cena","ipasibas","kategorija","kods","noliktava","nosaukums","razotajs"]}');

create table PASUTIJUMI_JSON(
  ID      number(6) primary key,
  IEVADE  varchar2(10),
  DOK     JSON VALIDATE '{"type":"object","properties":{"nr":{"type":"integer"},"statuss":{"type":"string","enum":["jauns","apmaksāts","nosūtīts","piegādāts","atcelts"]},"datums":{"type":"string"},"klients":{"type":"object","properties":{"id":{"type":"string"},"vards":{"type":"string"},"uzvards":{"type":"string"},"epasts":{"type":"string"},"pilseta":{"type":"string"}},"required":["epasts","id","pilseta","uzvards","vards"]},"piegade":{"type":"object","properties":{"veids":{"type":"string","enum":["kurjers","pakomāts","veikals"]},"adrese":{"type":"string"},"cena":{"type":"number"}},"required":["adrese","cena","veids"]},"rindas":{"type":"array","items":{"type":"object","properties":{"produkts":{"type":"string"},"daudzums":{"type":"integer","minimum":1},"cena":{"type":"number"}},"required":["cena","daudzums","produkts"]},"minItems":1},"summa":{"type":"number"}},"required":["datums","klients","nr","piegade","rindas","statuss","summa"]}');
