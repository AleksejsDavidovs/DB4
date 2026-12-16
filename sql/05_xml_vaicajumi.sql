-- =====================================================================
-- 05. XML vaicājumi: XMLTable, XMLQuery, XMLCast (5.-7. uzdevums)
-- Ģenerēts ar scripts/queries.py. Katram vaicājumam izvadīts rindu skaits
-- un pirmās 8 rezultāta rindas; laiks (set timing) ir viena izpilde.
-- =====================================================================
set echo on
set define off
set sqlblanklines on
set linesize 250 pagesize 200 long 4000 longchunksize 4000
set trimspool on tab off
set timing on
whenever sqlerror continue

column NOSAUKUMS format a22
column PILSETA format a12
column TIPS format a12
column KOPSAVILKUMS format a200
column REZULTATS format a200
column EPASTS format a28
column VALSTS format a16
column ID format a8

prompt ===== T1 (XMLTable): 4-5 zvaigžņu viesnīcu numuri ar cenu virs 150 EUR (ligzdota kolekcija) =====
select count(*) RINDU_SKAITS from (
select v.nosaukums, v.pilseta, v.zvaigznes, n.nr, n.tips, n.cena
  from VIESNICAS_XML x,
       XMLTable('/viesnica' PASSING x.OBJECT_VALUE
         COLUMNS nosaukums varchar2(60) PATH 'nosaukums',
                 pilseta   varchar2(30) PATH 'adrese/pilseta',
                 zvaigznes number(1)    PATH '@zvaigznes',
                 numuri    XMLType      PATH 'numuri') v,
       XMLTable('/numuri/numurs' PASSING v.numuri
         COLUMNS nr   number(4)    PATH '@nr',
                 tips varchar2(20) PATH '@tips',
                 cena number(8,2)  PATH 'cena') n
 where v.zvaigznes >= 4
   and n.cena > 150
 order by n.cena desc, v.nosaukums, n.nr
);
select * from (
select v.nosaukums, v.pilseta, v.zvaigznes, n.nr, n.tips, n.cena
  from VIESNICAS_XML x,
       XMLTable('/viesnica' PASSING x.OBJECT_VALUE
         COLUMNS nosaukums varchar2(60) PATH 'nosaukums',
                 pilseta   varchar2(30) PATH 'adrese/pilseta',
                 zvaigznes number(1)    PATH '@zvaigznes',
                 numuri    XMLType      PATH 'numuri') v,
       XMLTable('/numuri/numurs' PASSING v.numuri
         COLUMNS nr   number(4)    PATH '@nr',
                 tips varchar2(20) PATH '@tips',
                 cena number(8,2)  PATH 'cena') n
 where v.zvaigznes >= 4
   and n.cena > 150
 order by n.cena desc, v.nosaukums, n.nr
) fetch first 8 rows only;

prompt ===== T2 (XMLTable): Apstiprināto rezervāciju ieņēmumi pa pilsētām (divu dokumentu tabulu savienojums) =====
select count(*) RINDU_SKAITS from (
select v.pilseta, count(*) rezervaciju_skaits, sum(r.summa) kopsumma,
       round(avg(r.naktis), 2) vid_naktis
  from REZERVACIJAS_XML rx,
       XMLTable('/rezervacija' PASSING rx.DOKUMENTS
         COLUMNS viesnica_id varchar2(10)  PATH 'viesnica_id',
                 statuss     varchar2(20)  PATH '@statuss',
                 naktis      number(3)     PATH 'periods/naktis',
                 summa       number(10,2)  PATH 'summa') r,
       VIESNICAS_XML vx,
       XMLTable('/viesnica' PASSING vx.OBJECT_VALUE
         COLUMNS id      varchar2(10) PATH '@id',
                 pilseta varchar2(30) PATH 'adrese/pilseta') v
 where r.viesnica_id = v.id
   and r.statuss = 'apstiprināta'
 group by v.pilseta
 order by kopsumma desc
);
select * from (
select v.pilseta, count(*) rezervaciju_skaits, sum(r.summa) kopsumma,
       round(avg(r.naktis), 2) vid_naktis
  from REZERVACIJAS_XML rx,
       XMLTable('/rezervacija' PASSING rx.DOKUMENTS
         COLUMNS viesnica_id varchar2(10)  PATH 'viesnica_id',
                 statuss     varchar2(20)  PATH '@statuss',
                 naktis      number(3)     PATH 'periods/naktis',
                 summa       number(10,2)  PATH 'summa') r,
       VIESNICAS_XML vx,
       XMLTable('/viesnica' PASSING vx.OBJECT_VALUE
         COLUMNS id      varchar2(10) PATH '@id',
                 pilseta varchar2(30) PATH 'adrese/pilseta') v
 where r.viesnica_id = v.id
   and r.statuss = 'apstiprināta'
 group by v.pilseta
 order by kopsumma desc
) fetch first 8 rows only;

prompt ===== Q1 (XMLQuery): Jauna kopsavilkuma dokumenta konstruēšana katrai viesnīcai (agregāti dokumenta iekšienē) =====
select count(*) RINDU_SKAITS from (
select XMLSerialize(CONTENT
         XMLQuery('for $v in /viesnica
                   return <kopsavilkums id="{$v/@id}" pilseta="{$v/adrese/pilseta}">
                            <nosaukums>{$v/nosaukums/text()}</nosaukums>
                            <numuru_skaits>{count($v/numuri/numurs)}</numuru_skaits>
                            <min_cena>{min($v/numuri/numurs/cena)}</min_cena>
                            <max_cena>{max($v/numuri/numurs/cena)}</max_cena>
                          </kopsavilkums>'
                  PASSING x.OBJECT_VALUE RETURNING CONTENT) AS CLOB) kopsavilkums
  from VIESNICAS_XML x
);
select * from (
select XMLSerialize(CONTENT
         XMLQuery('for $v in /viesnica
                   return <kopsavilkums id="{$v/@id}" pilseta="{$v/adrese/pilseta}">
                            <nosaukums>{$v/nosaukums/text()}</nosaukums>
                            <numuru_skaits>{count($v/numuri/numurs)}</numuru_skaits>
                            <min_cena>{min($v/numuri/numurs/cena)}</min_cena>
                            <max_cena>{max($v/numuri/numurs/cena)}</max_cena>
                          </kopsavilkums>'
                  PASSING x.OBJECT_VALUE RETURNING CONTENT) AS CLOB) kopsavilkums
  from VIESNICAS_XML x
) fetch first 8 rows only;

prompt ===== Q2 (XMLQuery + XMLExists): Ārvalstu klientu apstiprinātās rezervācijas ar SPA: dokumenta fragmenta izgūšana =====
select count(*) RINDU_SKAITS from (
select XMLSerialize(CONTENT
         XMLQuery('for $r in /rezervacija
                   return <spa_rezervacija id="{$r/@id}" viesnica="{$r/viesnica_id}">
                            {$r/klients/uzvards, $r/klients/valsts,
                             $r/pakalpojumi/pakalpojums[@kods="SPA"], $r/summa}
                          </spa_rezervacija>'
                  PASSING rx.DOKUMENTS RETURNING CONTENT) AS CLOB) rezultats
  from REZERVACIJAS_XML rx
 where XMLExists('/rezervacija[@statuss="apstiprināta"
                               and klients/valsts != "Latvija"
                               and pakalpojumi/pakalpojums/@kods = "SPA"]'
                 PASSING rx.DOKUMENTS)
);
select * from (
select XMLSerialize(CONTENT
         XMLQuery('for $r in /rezervacija
                   return <spa_rezervacija id="{$r/@id}" viesnica="{$r/viesnica_id}">
                            {$r/klients/uzvards, $r/klients/valsts,
                             $r/pakalpojumi/pakalpojums[@kods="SPA"], $r/summa}
                          </spa_rezervacija>'
                  PASSING rx.DOKUMENTS RETURNING CONTENT) AS CLOB) rezultats
  from REZERVACIJAS_XML rx
 where XMLExists('/rezervacija[@statuss="apstiprināta"
                               and klients/valsts != "Latvija"
                               and pakalpojumi/pakalpojums/@kods = "SPA"]'
                 PASSING rx.DOKUMENTS)
) fetch first 8 rows only;

prompt ===== C1 (XMLCast): Latvijas 5 zvaigžņu viesnīcu skalāro vērtību izgūšana un filtrēšana =====
select count(*) RINDU_SKAITS from (
select XMLCast(XMLQuery('/viesnica/@id' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(10)) id,
       XMLCast(XMLQuery('/viesnica/nosaukums' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) nosaukums,
       XMLCast(XMLQuery('/viesnica/adrese/pilseta' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) pilseta,
       XMLCast(XMLQuery('/viesnica/kontakti/epasts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) epasts
  from VIESNICAS_XML x
 where XMLCast(XMLQuery('/viesnica/@zvaigznes' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS number) = 5
   and XMLCast(XMLQuery('/viesnica/adrese/valsts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) = 'Latvija'
 order by pilseta, nosaukums
);
select * from (
select XMLCast(XMLQuery('/viesnica/@id' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(10)) id,
       XMLCast(XMLQuery('/viesnica/nosaukums' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) nosaukums,
       XMLCast(XMLQuery('/viesnica/adrese/pilseta' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) pilseta,
       XMLCast(XMLQuery('/viesnica/kontakti/epasts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) epasts
  from VIESNICAS_XML x
 where XMLCast(XMLQuery('/viesnica/@zvaigznes' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS number) = 5
   and XMLCast(XMLQuery('/viesnica/adrese/valsts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) = 'Latvija'
 order by pilseta, nosaukums
) fetch first 8 rows only;

prompt ===== C2 (XMLCast): Apstiprināto rezervāciju agregācija pa klientu valstīm (visi 30 000 dokumenti) =====
select count(*) RINDU_SKAITS from (
select XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30)) valsts,
       count(*) skaits,
       sum(XMLCast(XMLQuery('/rezervacija/summa' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number(12,2))) kopsumma,
       round(avg(XMLCast(XMLQuery('/rezervacija/periods/naktis' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number)), 2) vid_naktis
  from REZERVACIJAS_XML rx
 where XMLCast(XMLQuery('/rezervacija/@statuss' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(20)) = 'apstiprināta'
 group by XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30))
 order by kopsumma desc
);
select * from (
select XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30)) valsts,
       count(*) skaits,
       sum(XMLCast(XMLQuery('/rezervacija/summa' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number(12,2))) kopsumma,
       round(avg(XMLCast(XMLQuery('/rezervacija/periods/naktis' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number)), 2) vid_naktis
  from REZERVACIJAS_XML rx
 where XMLCast(XMLQuery('/rezervacija/@statuss' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(20)) = 'apstiprināta'
 group by XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30))
 order by kopsumma desc
) fetch first 8 rows only;

exit
