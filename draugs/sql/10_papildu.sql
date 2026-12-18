-- 10_papildu.sql : papildu eksperimenti (FreeSQL skriptiem, kas satur &&, jāsāk ar SET DEFINE OFF)

-- Procedūra patvaļīga vaicājuma teksta mērīšanai (tāda pati kā MERIJUMI.VIENS)
create or replace procedure MERIT_TXT(p_kods varchar2, p_sql varchar2, p_reizes pls_integer) is
  c integer; ign integer; cnt integer; d dbms_sql.desc_tab2; v varchar2(4000); s varchar2(32767);
  n number; chk number; t0 timestamp(6); t1 timestamp(6); ms number;
begin
  for r in 1 .. p_reizes loop
    n := 0; chk := 0;
    t0 := systimestamp;
    c := dbms_sql.open_cursor;
    dbms_sql.parse(c, p_sql, dbms_sql.native);
    dbms_sql.describe_columns2(c, cnt, d);
    for i in 1 .. cnt loop dbms_sql.define_column(c, i, v, 4000); end loop;
    ign := dbms_sql.execute(c);
    loop
      exit when dbms_sql.fetch_rows(c) = 0;
      n := n + 1; s := null;
      for i in 1 .. cnt loop dbms_sql.column_value(c, i, v); s := s || '|' || v; end loop;
      chk := mod(chk + dbms_utility.get_hash_value(s, 0, 1073741824), 1000000000000);
    end loop;
    dbms_sql.close_cursor(c);
    t1 := systimestamp;
    ms := extract(minute from (t1 - t0)) * 60000 + extract(second from (t1 - t0)) * 1000;
    dbms_output.put_line('#;' || p_kods || ';' || r || ';' || to_char(ms, 'FM999990.00') || ';' || n || ';' || chk);
  end loop;
end MERIT_TXT;
/

-- E1. T2/JT2 pārrakstīšana. Izpildes plānā T2 un JT2 produktu tabula tiek savienota ar MERGE JOIN CARTESIAN,
-- t.i., katram pasūtījumam tiek no jauna apstrādāti visi 300 produktu dokumenti. Pārrakstītajā variantā
-- produktu kodi un kategorijas vienreiz tiek izvilkti relāciju formā (WITH ... MATERIALIZE), un tikai tad
-- savienoti ar pasūtījumu rindām.
declare
  t2b varchar2(4000) := q'~with pr as (
  select /*+ MATERIALIZE */ p.kods, p.kategorija
  from PRODUKTI_XML x,
       XMLTable('/produkts' PASSING x.OBJECT_VALUE
         COLUMNS kods varchar2(5) PATH '@kods', kategorija varchar2(30) PATH 'kategorija') p)
select pr.kategorija, count(*) rindu_sk, sum(r.daudzums) gab, sum(r.daudzums * r.cena) ienemumi
from PASUTIJUMI_XML px,
     XMLTable('/pasutijums' PASSING px.DOK
       COLUMNS statuss varchar2(12) PATH '@statuss', datums date PATH 'datums', rindas XMLType PATH 'rindas') o,
     XMLTable('/rindas/rinda' PASSING o.rindas
       COLUMNS produkts varchar2(5) PATH '@produkts', daudzums number(3) PATH '@daudzums',
               cena number(8,2) PATH '@cena') r,
     pr
where o.statuss = 'piegādāts' and o.datums >= date '2026-01-01' and r.produkts = pr.kods
group by pr.kategorija
order by ienemumi desc~';
  jt2b varchar2(4000) := q'~with pr as (
  select /*+ MATERIALIZE */ p.kods, p.kategorija
  from PRODUKTI_JSON j,
       JSON_TABLE(j.DOK, '$' COLUMNS (kods varchar2(5) PATH '$.kods', kategorija varchar2(30) PATH '$.kategorija')) p)
select pr.kategorija, count(*) rindu_sk, sum(o.daudzums) gab, sum(o.daudzums * o.cena) ienemumi
from PASUTIJUMI_JSON pj,
     JSON_TABLE(pj.DOK, '$'
       COLUMNS (statuss varchar2(12) PATH '$.statuss', datums date PATH '$.datums',
                NESTED PATH '$.rindas[*]'
                  COLUMNS (produkts varchar2(5) PATH '$.produkts', daudzums number(3) PATH '$.daudzums',
                           cena number(8,2) PATH '$.cena'))) o,
     pr
where o.statuss = 'piegādāts' and o.datums >= date '2026-01-01' and o.produkts = pr.kods
group by pr.kategorija
order by ienemumi desc~';
begin
  for r in 1 .. 5 loop
    MERIT_TXT('T2B', t2b, 1);
    MERIT_TXT('JT2B', jt2b, 1);
  end loop;
end;
/

-- XML variantā MATERIALIZE norāde netika ievērota (plāns nemainījās). Pārbaudīju, cik ilgi aizņem tikai
-- pasūtījumu rindu izvēršana (bez savienojuma ar produktiem):
declare
  a varchar2(4000) := q'~select count(*), sum(r.daudzums * r.cena) from PASUTIJUMI_XML px,
     XMLTable('/pasutijums' PASSING px.DOK COLUMNS statuss varchar2(12) PATH '@statuss', datums date PATH 'datums',
              rindas XMLType PATH 'rindas') o,
     XMLTable('/rindas/rinda' PASSING o.rindas COLUMNS produkts varchar2(5) PATH '@produkts',
              daudzums number(3) PATH '@daudzums', cena number(8,2) PATH '@cena') r
where o.statuss = 'piegādāts' and o.datums >= date '2026-01-01'~';
begin
  MERIT_TXT('XA', a, 3);
end;
/

-- T2E: abi saraksti WITH apakšvaicājumos ar "where rownum > 0" - tas aizliedz apakšvaicājuma apvienošanu
-- ar galveno vaicājumu, tāpēc rindas vispirms tiek iegūtas relāciju formā un tikai tad savienotas.
declare
  d varchar2(4000) := q'~with pr as (
  select p.kods, p.kategorija from PRODUKTI_XML x,
       XMLTable('/produkts' PASSING x.OBJECT_VALUE COLUMNS kods varchar2(5) PATH '@kods',
                kategorija varchar2(30) PATH 'kategorija') p
  where rownum > 0),
r as (
  select o.produkts, o.daudzums, o.cena from PASUTIJUMI_XML px,
       XMLTable('/pasutijums' PASSING px.DOK COLUMNS statuss varchar2(12) PATH '@statuss', datums date PATH 'datums',
                rindas XMLType PATH 'rindas') h,
       XMLTable('/rindas/rinda' PASSING h.rindas COLUMNS produkts varchar2(5) PATH '@produkts',
                daudzums number(3) PATH '@daudzums', cena number(8,2) PATH '@cena') o
  where h.statuss = 'piegādāts' and h.datums >= date '2026-01-01' and rownum > 0)
select pr.kategorija, count(*) rindu_sk, sum(r.daudzums) gab, sum(r.daudzums * r.cena) ienemumi
from r, pr
where r.produkts = pr.kods
group by pr.kategorija
order by ienemumi desc~';
begin
  MERIT_TXT('T2E', d, 5);
end;
/

-- E2. Indeksi: XMLIndex ar strukturēto komponenti (XML) un funkciju indekss (JSON)
create index PAS_XML_IX on PASUTIJUMI_XML(DOK) indextype is XDB.XMLIndex
  parameters ('XMLTable PAS_XML_ST ''/pasutijums''
                 COLUMNS statuss varchar2(12) PATH ''@statuss'',
                         summa   number(10,2) PATH ''summa'',
                         veids   varchar2(10) PATH ''piegade/@veids''');
create index PAS_XML_ST_IX on PAS_XML_ST(statuss, summa);
create index PAS_JSON_IX on PASUTIJUMI_JSON(
  json_value(DOK, '$.statuss' returning varchar2(12)),
  json_value(DOK, '$.summa'   returning number(10,2)));
begin
  dbms_stats.gather_table_stats(user, 'PASUTIJUMI_XML', cascade => true);
  dbms_stats.gather_table_stats(user, 'PAS_XML_ST', cascade => true);
  dbms_stats.gather_table_stats(user, 'PASUTIJUMI_JSON', cascade => true);
end;
/
begin
  MERIJUMI.IZPILDIT('C1,JC1,C2,JC2', 1, 'ar_indeksu');
  MERIJUMI.IZPILDIT('C1,JC1,C2,JC2', 5);
end;
/
-- pēc eksperimenta indeksi izdzēsti (vietas dēļ)
drop index PAS_XML_IX;
drop index PAS_JSON_IX;
