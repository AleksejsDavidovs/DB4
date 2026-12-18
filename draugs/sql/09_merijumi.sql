-- 09_merijumi.sql : ātrdarbības mērīšana.
-- Procedūra VIENS izpilda vaicājumu ar DBMS_SQL (parse + execute + visu rindu fetch) un izmēra laiku ar SYSTIMESTAMP.
-- Rezultāta rindām tiek aprēķināta kontrolsumma (vienādiem rezultātiem XML un JSON variantā tā sakrīt).
create or replace package MERIJUMI as
  procedure IZPILDIT(p_kodi varchar2, p_reizes pls_integer default 1, p_birka varchar2 default null);
end MERIJUMI;
/
create or replace package body MERIJUMI as
  type t_vaic is table of varchar2(32767) index by varchar2(10);
  g_q t_vaic;
  procedure VIENS(p_kods varchar2, p_nr pls_integer, p_birka varchar2) is
    c integer; ign integer; cnt integer; d dbms_sql.desc_tab2; v varchar2(4000); s varchar2(32767);
    n number := 0; chk number := 0; t0 timestamp(6); t1 timestamp(6); ms number;
    q varchar2(32767) := g_q(p_kods);
  begin
    if p_birka is not null then q := q || ' /* ' || p_birka || ' */'; end if;   -- jauns SQL teksts = cietā parsēšana
    t0 := systimestamp;
    c := dbms_sql.open_cursor;
    dbms_sql.parse(c, q, dbms_sql.native);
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
    dbms_output.put_line('#;' || p_kods || ';' || p_nr || ';' || to_char(ms, 'FM999990.00') || ';' || n || ';' || chk);
  exception when others then
    if dbms_sql.is_open(c) then dbms_sql.close_cursor(c); end if;
    dbms_output.put_line('#;' || p_kods || ';' || p_nr || ';KLUDA;' || substr(sqlerrm, 1, 300));
  end VIENS;
  procedure IZPILDIT(p_kodi varchar2, p_reizes pls_integer default 1, p_birka varchar2 default null) is
    k varchar2(10); i pls_integer;
  begin
    for r in 1 .. p_reizes loop
      i := 1;
      loop
        k := regexp_substr(p_kodi, '[^,]+', 1, i);
        exit when k is null;
        VIENS(trim(k), r, p_birka);
        i := i + 1;
      end loop;
    end loop;
  end IZPILDIT;
begin
  g_q('T1') := q'~select p.kods, p.nosaukums, p.cena, n.vieta, n.atlikums
from PRODUKTI_XML x,
     XMLTable('/produkts' PASSING x.OBJECT_VALUE
       COLUMNS kods       varchar2(5)   PATH '@kods',
               aktivs     varchar2(5)   PATH '@aktivs',
               nosaukums  varchar2(60)  PATH 'nosaukums',
               kategorija varchar2(30)  PATH 'kategorija',
               cena       number(8,2)   PATH 'cena',
               noliktava  XMLType       PATH 'noliktava') p,
     XMLTable('/noliktava/atlikums' PASSING p.noliktava
       COLUMNS vieta     varchar2(20) PATH '@vieta',
               atlikums  number(4)    PATH '.') n
where p.kategorija = 'Elektronika'
  and p.aktivs = 'true'
  and n.vieta = 'Rīga'
  and n.atlikums > 0
order by p.kods~';
  g_q('T2') := q'~select pr.kategorija,
       count(*)                         rindu_sk,
       sum(r.daudzums)                  gab,
       sum(r.daudzums * r.cena)         ienemumi
from PASUTIJUMI_XML px,
     XMLTable('/pasutijums' PASSING px.DOK
       COLUMNS statuss varchar2(12) PATH '@statuss',
               datums  date         PATH 'datums',
               rindas  XMLType      PATH 'rindas') o,
     XMLTable('/rindas/rinda' PASSING o.rindas
       COLUMNS produkts varchar2(5)  PATH '@produkts',
               daudzums number(3)    PATH '@daudzums',
               cena     number(8,2)  PATH '@cena') r,
     PRODUKTI_XML x,
     XMLTable('/produkts' PASSING x.OBJECT_VALUE
       COLUMNS kods       varchar2(5)  PATH '@kods',
               kategorija varchar2(30) PATH 'kategorija') pr
where o.statuss = 'piegādāts'
  and o.datums >= date '2026-01-01'
  and r.produkts = pr.kods
group by pr.kategorija
order by ienemumi desc~';
  g_q('Q1') := q'~select px.ID,
       XMLSerialize(CONTENT XMLQuery('for $p in /pasutijums
                 let $r := $p/rindas/rinda
                 return <kopsavilkums nr="{$p/@nr}" klients="{$p/klients/@id}">
                          <rindas>{count($r)}</rindas>
                          <preces>{sum($r/@daudzums)}</preces>
                          <dargaka_rinda>{max(for $x in $r return $x/@daudzums * $x/@cena)}</dargaka_rinda>
                        </kopsavilkums>'
                PASSING px.DOK RETURNING CONTENT) AS varchar2(4000)) kopsavilkums
from PASUTIJUMI_XML px
where XMLExists('/pasutijums[klients/pilseta = "Liepāja" and piegade/@veids = "kurjers"]'
                PASSING px.DOK)
order by px.ID~';
  g_q('Q2') := q'~select px.ID,
       XMLSerialize(CONTENT XMLQuery('/pasutijums/rindas/rinda[@daudzums = 4]'
                                     PASSING px.DOK RETURNING CONTENT) AS varchar2(4000)) rindas
from PASUTIJUMI_XML px
where XMLExists('/pasutijums[@statuss = "piegādāts"]/rindas/rinda[@daudzums = 4]' PASSING px.DOK)
order by px.ID~';
  g_q('C1') := q'~select XMLCast(XMLQuery('/pasutijums/@nr'             PASSING px.DOK RETURNING CONTENT) as number(6))     nr,
       XMLCast(XMLQuery('/pasutijums/datums'          PASSING px.DOK RETURNING CONTENT) as date)          datums,
       XMLCast(XMLQuery('/pasutijums/klients/uzvards' PASSING px.DOK RETURNING CONTENT) as varchar2(30))  uzvards,
       XMLCast(XMLQuery('/pasutijums/summa'           PASSING px.DOK RETURNING CONTENT) as number(10,2))  summa
from PASUTIJUMI_XML px
where XMLCast(XMLQuery('/pasutijums/@statuss' PASSING px.DOK RETURNING CONTENT) as varchar2(12)) = 'atcelts'
  and XMLCast(XMLQuery('/pasutijums/summa'    PASSING px.DOK RETURNING CONTENT) as number(10,2)) > 1000
order by nr~';
  g_q('C2') := q'~select XMLCast(XMLQuery('/pasutijums/piegade/@veids' PASSING px.DOK RETURNING CONTENT) as varchar2(10)) veids,
       count(*) skaits,
       sum(XMLCast(XMLQuery('/pasutijums/summa' PASSING px.DOK RETURNING CONTENT) as number(10,2))) kopsumma,
       round(avg(XMLCast(XMLQuery('/pasutijums/summa' PASSING px.DOK RETURNING CONTENT) as number(10,2))), 2) vid_summa
from PASUTIJUMI_XML px
group by XMLCast(XMLQuery('/pasutijums/piegade/@veids' PASSING px.DOK RETURNING CONTENT) as varchar2(10))
order by veids~';
  g_q('JT1') := q'~select p.kods, p.nosaukums, p.cena, p.vieta, p.atlikums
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
order by p.kods~';
  g_q('JT2') := q'~select pr.kategorija,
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
order by ienemumi desc~';
  g_q('JQ1') := q'~select pj.ID,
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
order by pj.ID~';
  g_q('JQ2') := q'~select pj.ID,
       JSON_QUERY(pj.DOK, '$.rindas[*]?(@.daudzums == 4)' RETURNING varchar2(4000) WITH ARRAY WRAPPER) rindas
from PASUTIJUMI_JSON pj
where JSON_EXISTS(pj.DOK, '$?(@.statuss == "piegādāts" && exists(@.rindas[*]?(@.daudzums == 4)))')
order by pj.ID~';
  g_q('JC1') := q'~select JSON_VALUE(pj.DOK, '$.nr'              RETURNING number(6))     nr,
       JSON_VALUE(pj.DOK, '$.datums'          RETURNING date)          datums,
       JSON_VALUE(pj.DOK, '$.klients.uzvards' RETURNING varchar2(30))  uzvards,
       JSON_VALUE(pj.DOK, '$.summa'           RETURNING number(10,2))  summa
from PASUTIJUMI_JSON pj
where JSON_VALUE(pj.DOK, '$.statuss' RETURNING varchar2(12)) = 'atcelts'
  and JSON_VALUE(pj.DOK, '$.summa'   RETURNING number(10,2)) > 1000
order by nr~';
  g_q('JC2') := q'~select JSON_VALUE(pj.DOK, '$.piegade.veids' RETURNING varchar2(10)) veids,
       count(*) skaits,
       sum(JSON_VALUE(pj.DOK, '$.summa' RETURNING number(10,2))) kopsumma,
       round(avg(JSON_VALUE(pj.DOK, '$.summa' RETURNING number(10,2))), 2) vid_summa
from PASUTIJUMI_JSON pj
group by JSON_VALUE(pj.DOK, '$.piegade.veids' RETURNING varchar2(10))
order by veids~';
end MERIJUMI;
/

-- Mērījumu izpilde (skriptam jāsākas ar SET DEFINE OFF, jo JSON filtros ir &&):
-- 1) pirmā izpilde ar jaunu SQL tekstu:
begin MERIJUMI.IZPILDIT('T1,JT1,T2,JT2,Q1,JQ1,Q2,JQ2,C1,JC1,C2,JC2', 1, 'pirma'); end;
/
-- 2) 5 atkārtojumi, XML un JSON pamīšus:
begin MERIJUMI.IZPILDIT('T1,JT1,T2,JT2,Q1,JQ1,Q2,JQ2,C1,JC1,C2,JC2', 5); end;
/
