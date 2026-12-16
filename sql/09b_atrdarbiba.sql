-- =====================================================================
-- 09b. Ātrdarbības mērījumi (5.-7. un 12.-13. uzdevums)
-- Ģenerēts ar scripts/queries.py. Katram vaicājumu pārim: 1 iesildīšanas
-- izpilde (netiek saglabāta) un 7 mērījumi, XML un JSON izpildot pārmaiņus.
-- =====================================================================
set echo on
set define off
set sqlblanklines on
set serveroutput on size unlimited
set linesize 200 pagesize 200
whenever sqlerror continue

truncate table ATRDARBIBAS_MERIJUMI;

begin
  MERIT_PARI(p_kods => 'T1', p_xml_funkcija => 'XMLTable', p_json_funkcija => 'JSON_TABLE',
    p_apraksts => '4-5 zvaigžņu viesnīcu numuri ar cenu virs 150 EUR (ligzdota kolekcija)',
    p_xml_sql => q'~select v.nosaukums, v.pilseta, v.zvaigznes, n.nr, n.tips, n.cena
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
 order by n.cena desc, v.nosaukums, n.nr~',
    p_json_sql => q'~select j.nosaukums, j.pilseta, j.zvaigznes, j.nr, j.tips, j.cena
  from VIESNICAS_JSON x,
       JSON_TABLE(x.DOKUMENTS, '$'
         COLUMNS (nosaukums varchar2(60) PATH '$.nosaukums',
                  pilseta   varchar2(30) PATH '$.adrese.pilseta',
                  zvaigznes number(1)    PATH '$.zvaigznes',
                  NESTED PATH '$.numuri[*]'
                    COLUMNS (nr   number(4)    PATH '$.nr',
                             tips varchar2(20) PATH '$.tips',
                             cena number(8,2)  PATH '$.cena'))) j
 where j.zvaigznes >= 4
   and j.cena > 150
 order by j.cena desc, j.nosaukums, j.nr~',
    p_reizes => 7);
end;
/

begin
  MERIT_PARI(p_kods => 'T2', p_xml_funkcija => 'XMLTable', p_json_funkcija => 'JSON_TABLE',
    p_apraksts => 'Apstiprināto rezervāciju ieņēmumi pa pilsētām (divu dokumentu tabulu savienojums)',
    p_xml_sql => q'~select v.pilseta, count(*) rezervaciju_skaits, sum(r.summa) kopsumma,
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
 order by kopsumma desc~',
    p_json_sql => q'~select v.pilseta, count(*) rezervaciju_skaits, sum(r.summa) kopsumma,
       round(avg(r.naktis), 2) vid_naktis
  from REZERVACIJAS_JSON rj,
       JSON_TABLE(rj.DOKUMENTS, '$'
         COLUMNS (viesnica_id varchar2(10) PATH '$.viesnica_id',
                  statuss     varchar2(20) PATH '$.statuss',
                  naktis      number(3)    PATH '$.periods.naktis',
                  summa       number(10,2) PATH '$.summa')) r,
       VIESNICAS_JSON vj,
       JSON_TABLE(vj.DOKUMENTS, '$'
         COLUMNS (id      varchar2(10) PATH '$.id',
                  pilseta varchar2(30) PATH '$.adrese.pilseta')) v
 where r.viesnica_id = v.id
   and r.statuss = 'apstiprināta'
 group by v.pilseta
 order by kopsumma desc~',
    p_reizes => 7);
end;
/

begin
  MERIT_PARI(p_kods => 'Q1', p_xml_funkcija => 'XMLQuery', p_json_funkcija => 'JSON_OBJECT + JSON_TABLE',
    p_apraksts => 'Jauna kopsavilkuma dokumenta konstruēšana katrai viesnīcai (agregāti dokumenta iekšienē)',
    p_xml_sql => q'~select XMLSerialize(CONTENT
         XMLQuery('for $v in /viesnica
                   return <kopsavilkums id="{$v/@id}" pilseta="{$v/adrese/pilseta}">
                            <nosaukums>{$v/nosaukums/text()}</nosaukums>
                            <numuru_skaits>{count($v/numuri/numurs)}</numuru_skaits>
                            <min_cena>{min($v/numuri/numurs/cena)}</min_cena>
                            <max_cena>{max($v/numuri/numurs/cena)}</max_cena>
                          </kopsavilkums>'
                  PASSING x.OBJECT_VALUE RETURNING CONTENT) AS CLOB) kopsavilkums
  from VIESNICAS_XML x~',
    p_json_sql => q'~select JSON_OBJECT(
         'id'            VALUE j.id,
         'pilseta'       VALUE j.pilseta,
         'nosaukums'     VALUE j.nosaukums,
         'numuru_skaits' VALUE count(*),
         'min_cena'      VALUE min(j.cena),
         'max_cena'      VALUE max(j.cena)
         RETURNING CLOB) kopsavilkums
  from VIESNICAS_JSON x,
       JSON_TABLE(x.DOKUMENTS, '$'
         COLUMNS (id        varchar2(10) PATH '$.id',
                  pilseta   varchar2(30) PATH '$.adrese.pilseta',
                  nosaukums varchar2(60) PATH '$.nosaukums',
                  NESTED PATH '$.numuri[*]' COLUMNS (cena number(8,2) PATH '$.cena'))) j
 group by x.ID, j.id, j.pilseta, j.nosaukums~',
    p_reizes => 7);
end;
/

begin
  MERIT_PARI(p_kods => 'Q2', p_xml_funkcija => 'XMLQuery + XMLExists', p_json_funkcija => 'JSON_QUERY + JSON_EXISTS',
    p_apraksts => 'Ārvalstu klientu apstiprinātās rezervācijas ar SPA: dokumenta fragmenta izgūšana',
    p_xml_sql => q'~select XMLSerialize(CONTENT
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
                 PASSING rx.DOKUMENTS)~',
    p_json_sql => q'~select JSON_OBJECT(
         'id'       VALUE json_value(rj.DOKUMENTS, '$.id'),
         'viesnica' VALUE json_value(rj.DOKUMENTS, '$.viesnica_id'),
         'uzvards'  VALUE json_value(rj.DOKUMENTS, '$.klients.uzvards'),
         'valsts'   VALUE json_value(rj.DOKUMENTS, '$.klients.valsts'),
         'spa'      VALUE json_query(rj.DOKUMENTS, '$.pakalpojumi[*]?(@.kods == "SPA")') FORMAT JSON,
         'summa'    VALUE json_value(rj.DOKUMENTS, '$.summa' RETURNING number)
         RETURNING CLOB) rezultats
  from REZERVACIJAS_JSON rj
 where JSON_EXISTS(rj.DOKUMENTS,
         '$?(@.statuss == "apstiprināta" && @.klients.valsts != "Latvija"
             && @.pakalpojumi[*].kods == "SPA")')~',
    p_reizes => 7);
end;
/

begin
  MERIT_PARI(p_kods => 'C1', p_xml_funkcija => 'XMLCast', p_json_funkcija => 'JSON_VALUE',
    p_apraksts => 'Latvijas 5 zvaigžņu viesnīcu skalāro vērtību izgūšana un filtrēšana',
    p_xml_sql => q'~select XMLCast(XMLQuery('/viesnica/@id' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(10)) id,
       XMLCast(XMLQuery('/viesnica/nosaukums' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) nosaukums,
       XMLCast(XMLQuery('/viesnica/adrese/pilseta' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) pilseta,
       XMLCast(XMLQuery('/viesnica/kontakti/epasts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(60)) epasts
  from VIESNICAS_XML x
 where XMLCast(XMLQuery('/viesnica/@zvaigznes' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS number) = 5
   and XMLCast(XMLQuery('/viesnica/adrese/valsts' PASSING x.OBJECT_VALUE RETURNING CONTENT) AS varchar2(30)) = 'Latvija'
 order by pilseta, nosaukums~',
    p_json_sql => q'~select json_value(x.DOKUMENTS, '$.id' RETURNING varchar2(10)) id,
       json_value(x.DOKUMENTS, '$.nosaukums' RETURNING varchar2(60)) nosaukums,
       json_value(x.DOKUMENTS, '$.adrese.pilseta' RETURNING varchar2(30)) pilseta,
       json_value(x.DOKUMENTS, '$.kontakti.epasts' RETURNING varchar2(60)) epasts
  from VIESNICAS_JSON x
 where json_value(x.DOKUMENTS, '$.zvaigznes' RETURNING number) = 5
   and json_value(x.DOKUMENTS, '$.adrese.valsts' RETURNING varchar2(30)) = 'Latvija'
 order by pilseta, nosaukums~',
    p_reizes => 7);
end;
/

begin
  MERIT_PARI(p_kods => 'C2', p_xml_funkcija => 'XMLCast', p_json_funkcija => 'JSON_VALUE',
    p_apraksts => 'Apstiprināto rezervāciju agregācija pa klientu valstīm (visi 30 000 dokumenti)',
    p_xml_sql => q'~select XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30)) valsts,
       count(*) skaits,
       sum(XMLCast(XMLQuery('/rezervacija/summa' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number(12,2))) kopsumma,
       round(avg(XMLCast(XMLQuery('/rezervacija/periods/naktis' PASSING rx.DOKUMENTS RETURNING CONTENT) AS number)), 2) vid_naktis
  from REZERVACIJAS_XML rx
 where XMLCast(XMLQuery('/rezervacija/@statuss' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(20)) = 'apstiprināta'
 group by XMLCast(XMLQuery('/rezervacija/klients/valsts' PASSING rx.DOKUMENTS RETURNING CONTENT) AS varchar2(30))
 order by kopsumma desc~',
    p_json_sql => q'~select json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30)) valsts,
       count(*) skaits,
       sum(json_value(rj.DOKUMENTS, '$.summa' RETURNING number(12,2))) kopsumma,
       round(avg(json_value(rj.DOKUMENTS, '$.periods.naktis' RETURNING number)), 2) vid_naktis
  from REZERVACIJAS_JSON rj
 where json_value(rj.DOKUMENTS, '$.statuss' RETURNING varchar2(20)) = 'apstiprināta'
 group by json_value(rj.DOKUMENTS, '$.klients.valsts' RETURNING varchar2(30))
 order by kopsumma desc~',
    p_reizes => 7);
end;
/

exit
