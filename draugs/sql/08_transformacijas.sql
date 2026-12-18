-- 08_transformacijas.sql : XML -> relāciju dati un relāciju dati -> XML (un JSON)

-- [8] XML dokumentu datu transformēšana relāciju datos.
-- No pasūtījumu dokumentiem ar XMLTable tiek izveidotas divas parastas relāciju tabulas:
-- PASUTIJUMI_REL (pasūtījuma galva) un RINDAS_REL (pasūtījuma rindas, 1:N).
create table PASUTIJUMI_REL as
select x.*
from PASUTIJUMI_XML px,
     XMLTable('/pasutijums' PASSING px.DOK
       COLUMNS nr        number(6)     PATH '@nr',
               statuss   varchar2(12)  PATH '@statuss',
               datums    date          PATH 'datums',
               klients   varchar2(5)   PATH 'klients/@id',
               uzvards   varchar2(30)  PATH 'klients/uzvards',
               pilseta   varchar2(20)  PATH 'klients/pilseta',
               piegade   varchar2(10)  PATH 'piegade/@veids',
               summa     number(10,2)  PATH 'summa') x;

create table RINDAS_REL as
select x.nr, r.*
from PASUTIJUMI_XML px,
     XMLTable('/pasutijums' PASSING px.DOK
       COLUMNS nr     number(6) PATH '@nr',
               rindas XMLType   PATH 'rindas') x,
     XMLTable('/rindas/rinda' PASSING x.rindas
       COLUMNS rindas_nr for ordinality,
               produkts  varchar2(5)  PATH '@produkts',
               daudzums  number(3)    PATH '@daudzums',
               cena      number(8,2)  PATH '@cena') r;

alter table PASUTIJUMI_REL add constraint PASUT_REL_PK primary key (nr);
alter table RINDAS_REL add constraint RINDAS_REL_FK foreign key (nr) references PASUTIJUMI_REL;

select (select count(*) from PASUTIJUMI_REL) pasutijumi, (select count(*) from RINDAS_REL) rindas from dual;

-- [9] Relāciju datu transformēšana XML formātā.
-- Katram Valmieras klientam tiek izveidots XML dokuments ar viņa piegādātajiem pasūtījumiem:
-- XMLElement - elements, XMLAttributes - atribūti, XMLForest - vairāki elementi no kolonām,
-- XMLAgg - apakšelementu apvienošana no vairākām rindām.
select XMLSerialize(DOCUMENT
         XMLElement("klients",
           XMLAttributes(p.klients as "id"),
           XMLElement("uzvards", max(p.uzvards)),
           XMLElement("pasutijumi",
             XMLAgg(
               XMLElement("pasutijums",
                 XMLAttributes(p.nr as "nr"),
                 XMLForest(to_char(p.datums, 'YYYY-MM-DD') as "datums", p.summa as "summa",
                           (select count(*) from RINDAS_REL r where r.nr = p.nr) as "rindas"))
               order by p.datums)),
           XMLElement("kopsumma", sum(p.summa)))
         AS clob INDENT SIZE = 2) klienta_xml
from PASUTIJUMI_REL p
where p.pilseta = 'Valmiera'
  and p.statuss = 'piegādāts'
group by p.klients
order by p.klients
fetch first 2 rows only;

-- Tas pats ar JSON funkcijām (salīdzinājumam): JSON_OBJECT, JSON_ARRAYAGG
select JSON_SERIALIZE(
         JSON_OBJECT('id' value p.klients,
                     'uzvards' value max(p.uzvards),
                     'pasutijumi' value JSON_ARRAYAGG(
                        JSON_OBJECT('nr' value p.nr,
                                    'datums' value to_char(p.datums, 'YYYY-MM-DD'),
                                    'summa' value p.summa,
                                    'rindas' value (select count(*) from RINDAS_REL r where r.nr = p.nr))
                        order by p.datums),
                     'kopsumma' value sum(p.summa))
         RETURNING clob PRETTY) klienta_json
from PASUTIJUMI_REL p
where p.pilseta = 'Valmiera'
  and p.statuss = 'piegādāts'
group by p.klients
order by p.klients
fetch first 2 rows only;
