-- =====================================================================
-- 05a. XML pamata vaicājumi uz parauga dokumentu V0001 (pēc metodisko
--      materiālu piemēriem): XMLTable(COLUMN_VALUE), XMLQuery (FLWOR),
--      XMLExists, XMLCast
-- =====================================================================
set echo on
set define off
set linesize 220 pagesize 200 long 4000 longchunksize 4000
set trimspool on tab off
column COLUMN_VALUE format a120
column REZULTATS format a160
column NOSAUKUMS format a30
whenever sqlerror continue

-- XMLTable bez COLUMNS: katrs atbilstošais mezgls ir atsevišķa rinda (COLUMN_VALUE)
select b.COLUMN_VALUE
  from VIESNICAS_XML a,
       XMLTable('/viesnica/numuri/numurs' PASSING a.OBJECT_VALUE) b
 where XMLExists('/viesnica[@id="V0001"]' PASSING a.OBJECT_VALUE);

-- Aizstājējzīme (*): dažāda veida mezgli
select b.COLUMN_VALUE
  from VIESNICAS_XML a,
       XMLTable('/viesnica/adrese/*' PASSING a.OBJECT_VALUE) b
 where XMLExists('/viesnica[@id="V0001"]' PASSING a.OBJECT_VALUE);

-- Teksta mezgli ar pozicionālu predikātu
select b.COLUMN_VALUE
  from VIESNICAS_XML a,
       XMLTable('/viesnica/numuri/numurs[2]/ertibas/ertiba/text()' PASSING a.OBJECT_VALUE) b
 where XMLExists('/viesnica[@id="V0001"]' PASSING a.OBJECT_VALUE);

-- XMLTable ar COLUMNS un FLWOR izteiksmi
select k.*
  from VIESNICAS_XML a,
       XMLTable('for $n in /viesnica/numuri/numurs where $n/cena > 100 return $n'
                PASSING a.OBJECT_VALUE
                COLUMNS NR number PATH '@nr', TIPS varchar2(20) PATH '@tips',
                        CENA number PATH 'cena', ERTIBA1 varchar2(20) PATH 'ertibas/ertiba[1]',
                        ERTIBA2 varchar2(20) PATH 'ertibas/ertiba[2]') k
 where XMLExists('/viesnica[@id="V0001"]' PASSING a.OBJECT_VALUE);

-- XMLQuery: ceļa izteiksme un FLWOR ar elementu konstruktoru un if-then-else
select XMLQuery('/viesnica/pakalpojumi' PASSING OBJECT_VALUE RETURNING CONTENT) REZULTATS
  from VIESNICAS_XML where XMLExists('/viesnica[@id="V0001"]' PASSING OBJECT_VALUE);

select XMLQuery(
         'for $n in /viesnica/numuri/numurs
          return <NUMURS nr="{$n/@nr}">
                   {$n/cena}
                   {if ($n/cena > 100) then "dārgs" else "lēts"}
                 </NUMURS>'
         PASSING OBJECT_VALUE RETURNING CONTENT) REZULTATS
  from VIESNICAS_XML where XMLExists('/viesnica[@id="V0001"]' PASSING OBJECT_VALUE);

-- XMLExists: dokumentu skaits, kas atbilst nosacījumam
select count(*) AR_SPA from VIESNICAS_XML
 where XMLExists('$p/viesnica/pakalpojumi/pakalpojums[@kods="SPA"]' PASSING OBJECT_VALUE as "p");
select count(*) RIGA_5_ZVAIGZNES from VIESNICAS_XML
 where XMLExists('$p/viesnica[@zvaigznes=5 and adrese/pilseta="Rīga"]' PASSING OBJECT_VALUE as "p");

-- XMLCast: XML fragmenta skalārā vērtība SQL datu tipā
select XMLCast(XMLQuery('/viesnica/nosaukums' PASSING OBJECT_VALUE RETURNING CONTENT) as varchar2(30)) NOSAUKUMS,
       XMLCast(XMLQuery('count(/viesnica/numuri/numurs)' PASSING OBJECT_VALUE RETURNING CONTENT) as number) NUMURI,
       XMLCast(XMLQuery('sum(/viesnica/numuri/numurs/cena)' PASSING OBJECT_VALUE RETURNING CONTENT) as number(10,2)) CENU_SUMMA
  from VIESNICAS_XML
 where XMLCast(XMLQuery('/viesnica/@id' PASSING OBJECT_VALUE RETURNING CONTENT) as varchar2(10)) <= 'V0005'
 order by 1;
exit
