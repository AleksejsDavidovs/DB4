-- 13_sqlldr_tabulas.sql : SQL*Loader ievades varianta sagatavošana.
-- Tabulas ar tādu pašu definīciju kā PASUTIJUMI_XML / PASUTIJUMI_JSON (tā pati shēma), kurās datus ievada SQL*Loader.
create table PASUTIJUMI_XML_SL(
  ID      number(6) primary key,
  IEVADE  varchar2(10),
  DOK     XMLType)
  XMLTYPE COLUMN DOK STORE AS BINARY XML
  XMLSCHEMA "pasutijums.xsd" ELEMENT "pasutijums";

create table PASUTIJUMI_JSON_SL(
  ID      number(6) primary key,
  IEVADE  varchar2(10),
  DOK     JSON VALIDATE '{"type":"object","properties":{"nr":{"type":"integer"},"statuss":{"type":"string","enum":["jauns","apmaksāts","nosūtīts","piegādāts","atcelts"]},"datums":{"type":"string"},"klients":{"type":"object","properties":{"id":{"type":"string"},"vards":{"type":"string"},"uzvards":{"type":"string"},"epasts":{"type":"string"},"pilseta":{"type":"string"}},"required":["epasts","id","pilseta","uzvards","vards"]},"piegade":{"type":"object","properties":{"veids":{"type":"string","enum":["kurjers","pakomāts","veikals"]},"adrese":{"type":"string"},"cena":{"type":"number"}},"required":["adrese","cena","veids"]},"rindas":{"type":"array","items":{"type":"object","properties":{"produkts":{"type":"string"},"daudzums":{"type":"integer","minimum":1},"cena":{"type":"number"}},"required":["cena","daudzums","produkts"]},"minItems":1},"summa":{"type":"number"}},"required":["datums","klients","nr","piegade","rindas","statuss","summa"]}');
