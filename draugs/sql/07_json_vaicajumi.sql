-- 07_json_vaicajumi.sql : JSON vaicājumi, kas atbilst XML vaicājumiem (tie paši dati, tas pats rezultāts)

-- [JT1] JSON_TABLE (atbilst T1). NESTED PATH aizstāj otro XMLTable - masīva noliktava elementi kļūst par rindām.
select p.kods, p.nosaukums, p.cena, p.vieta, p.atlikums
from PRODUKTI_JSON j,
     JSON_TABLE(j.DOK, '$'
       COLUMNS (kods       varchar2(5)  PATH '$.kods',
                aktivs     varchar2(5)  PATH '$.aktivs',
                nosaukums  varchar2(60) PATH '$.nosaukums',
                kategorija varchar2(30) PATH '$.kategorija',
                cena       number(8,2)  PATH '$.cena.summa',
                NESTED PATH '$.noliktava[*]'
                  COLUMNS (vieta    varchar2(20) PATH '$.vieta',
                           atlikums number(4)    PATH '$.atlikums'))) p
where p.kategorija = 'Elektronika'
  and p.aktivs = 'true'
  and p.vieta = 'Rīga'
  and p.atlikums > 0
order by p.kods;

-- [JT2] JSON_TABLE ar divām tabulām (atbilst T2)
select pr.kategorija,
       count(*)                  rindu_sk,
       sum(o.daudzums)           gab,
       sum(o.daudzums * o.cena)  ienemumi
from PASUTIJUMI_JSON pj,
     JSON_TABLE(pj.DOK, '$'
       COLUMNS (statuss varchar2(12) PATH '$.statuss',
                datums  date         PATH '$.datums',
                NESTED PATH '$.rindas[*]'
                  COLUMNS (produkts varchar2(5) PATH '$.produkts',
                           daudzums number(3)   PATH '$.daudzums',
                           cena     number(8,2) PATH '$.cena'))) o,
     PRODUKTI_JSON j,
     JSON_TABLE(j.DOK, '$'
       COLUMNS (kods       varchar2(5)  PATH '$.kods',
                kategorija varchar2(30) PATH '$.kategorija')) pr
where o.statuss = 'piegādāts'
  and o.datums >= date '2026-01-01'
  and o.produkts = pr.kods
group by pr.kategorija
order by ienemumi desc;

-- [JQ1] (atbilst Q1) JSON dokumenta konstruēšana ar JSON_OBJECT. Rindu skaitam un preču skaitam
-- izmantotas ceļa izteiksmju funkcijas size() un sum(); dārgākajai rindai vajadzīgs apakšvaicājums
-- ar JSON_TABLE, jo SQL/JSON ceļa valodā nav aprēķinu starp diviem laukiem (daudzums * cena).
select pj.ID,
       JSON_OBJECT(
         'nr'            value pj.DOK.nr.number(),
         'klients'       value pj.DOK.klients.id.string(),
         'rindas'        value JSON_VALUE(pj.DOK, '$.rindas.size()'),
         'preces'        value JSON_VALUE(pj.DOK, '$.rindas[*].daudzums.sum()'),
         'dargaka_rinda' value (select max(r.daudzums * r.cena)
                                from JSON_TABLE(pj.DOK, '$.rindas[*]'
                                       COLUMNS (daudzums number PATH '$.daudzums',
                                                cena     number PATH '$.cena')) r)
         RETURNING varchar2(4000)) kopsavilkums
from PASUTIJUMI_JSON pj
where JSON_EXISTS(pj.DOK, '$?(@.klients.pilseta == "Liepāja" && @.piegade.veids == "kurjers")')
order by pj.ID;

-- [JQ2] (atbilst Q2) JSON_QUERY ar filtru atgriež tikai atbilstošos masīva elementus, JSON_EXISTS atlasa dokumentus.
select pj.ID,
       JSON_QUERY(pj.DOK, '$.rindas[*]?(@.daudzums == 4)' RETURNING varchar2(4000) WITH ARRAY WRAPPER) rindas
from PASUTIJUMI_JSON pj
where JSON_EXISTS(pj.DOK, '$?(@.statuss == "piegādāts" && exists(@.rindas[*]?(@.daudzums == 4)))')
order by pj.ID;

-- [JC1] (atbilst C1) JSON_VALUE - skalāras vērtības ar norādītu SQL datu tipu
select JSON_VALUE(pj.DOK, '$.nr'              RETURNING number(6))     nr,
       JSON_VALUE(pj.DOK, '$.datums'          RETURNING date)          datums,
       JSON_VALUE(pj.DOK, '$.klients.uzvards' RETURNING varchar2(30))  uzvards,
       JSON_VALUE(pj.DOK, '$.summa'           RETURNING number(10,2))  summa
from PASUTIJUMI_JSON pj
where JSON_VALUE(pj.DOK, '$.statuss' RETURNING varchar2(12)) = 'atcelts'
  and JSON_VALUE(pj.DOK, '$.summa'   RETURNING number(10,2)) > 1000
order by nr;

-- [JC2] (atbilst C2) JSON_VALUE + grupēšana
select JSON_VALUE(pj.DOK, '$.piegade.veids' RETURNING varchar2(10)) veids,
       count(*) skaits,
       sum(JSON_VALUE(pj.DOK, '$.summa' RETURNING number(10,2))) kopsumma,
       round(avg(JSON_VALUE(pj.DOK, '$.summa' RETURNING number(10,2))), 2) vid_summa
from PASUTIJUMI_JSON pj
group by JSON_VALUE(pj.DOK, '$.piegade.veids' RETURNING varchar2(10))
order by veids;
