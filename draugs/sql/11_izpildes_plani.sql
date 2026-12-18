-- 11_izpildes_plani.sql : T2 un JT2 izpildes plāni (16.1. nodaļa)
column plan_table_output format a150
explain plan for
select pr.kategorija, count(*) rindu_sk, sum(r.daudzums) gab, sum(r.daudzums * r.cena) ienemumi
from PASUTIJUMI_XML px,
     XMLTable('/pasutijums' PASSING px.DOK
       COLUMNS statuss varchar2(12) PATH '@statuss', datums date PATH 'datums', rindas XMLType PATH 'rindas') o,
     XMLTable('/rindas/rinda' PASSING o.rindas
       COLUMNS produkts varchar2(5) PATH '@produkts', daudzums number(3) PATH '@daudzums',
               cena number(8,2) PATH '@cena') r,
     PRODUKTI_XML x,
     XMLTable('/produkts' PASSING x.OBJECT_VALUE
       COLUMNS kods varchar2(5) PATH '@kods', kategorija varchar2(30) PATH 'kategorija') pr
where o.statuss = 'piegādāts' and o.datums >= date '2026-01-01' and r.produkts = pr.kods
group by pr.kategorija
order by ienemumi desc;
select plan_table_output from table(dbms_xplan.display(null, null, 'BASIC +PREDICATE +COST +ROWS'));

explain plan for
select pr.kategorija, count(*) rindu_sk, sum(o.daudzums) gab, sum(o.daudzums * o.cena) ienemumi
from PASUTIJUMI_JSON pj,
     JSON_TABLE(pj.DOK, '$'
       COLUMNS (statuss varchar2(12) PATH '$.statuss', datums date PATH '$.datums',
                NESTED PATH '$.rindas[*]'
                  COLUMNS (produkts varchar2(5) PATH '$.produkts', daudzums number(3) PATH '$.daudzums',
                           cena number(8,2) PATH '$.cena'))) o,
     PRODUKTI_JSON j,
     JSON_TABLE(j.DOK, '$' COLUMNS (kods varchar2(5) PATH '$.kods', kategorija varchar2(30) PATH '$.kategorija')) pr
where o.statuss = 'piegādāts' and o.datums >= date '2026-01-01' and o.produkts = pr.kods
group by pr.kategorija
order by ienemumi desc;
select plan_table_output from table(dbms_xplan.display(null, null, 'BASIC +PREDICATE +COST +ROWS'));
