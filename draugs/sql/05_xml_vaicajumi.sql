-- 05_xml_vaicajumi.sql : XML vaicājumi (XMLTable, XMLQuery, XMLCast)

-- [T1] XMLTable: aktīvo elektronikas produktu atlikumi Rīgas noliktavā.
-- Pirmais XMLTable izvelk produkta laukus, otrais (pakārtotais) - noliktavas atlikumus no produkta
-- iekšējā saraksta (viena produkta dokuments -> vairākas rindas).
select p.kods, p.nosaukums, p.cena, n.vieta, n.atlikums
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
order by p.kods;

-- [T2] XMLTable ar divām tabulām: piegādāto pasūtījumu 2026. gada ieņēmumi pa produktu kategorijām.
-- Pasūtījuma rindas (XMLTable pār PASUTIJUMI_XML) tiek savienotas ar produktiem (XMLTable pār PRODUKTI_XML).
select pr.kategorija,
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
order by ienemumi desc;

-- [Q1] XMLQuery (FLWOR): katram Liepājas klienta pasūtījumam ar kurjera piegādi izveido jaunu XML
-- kopsavilkuma elementu - pasūtījuma nr, rindu skaits, preču skaits, dārgākā rinda.
select px.ID,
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
order by px.ID;

-- [Q2] XMLQuery + XMLExists: pasūtījumu rindas, kurās viena produkta pirkts 4 gab.,
-- atgrieztas kā XML fragments (tikai atbilstošās rindas no katra dokumenta).
-- XMLSerialize pārvērš XMLQuery rezultātu tekstā (lai to varētu izvadīt un salīdzināt).
select px.ID,
       XMLSerialize(CONTENT XMLQuery('/pasutijums/rindas/rinda[@daudzums = 4]'
                                     PASSING px.DOK RETURNING CONTENT) AS varchar2(4000)) rindas
from PASUTIJUMI_XML px
where XMLExists('/pasutijums[@statuss = "piegādāts"]/rindas/rinda[@daudzums = 4]' PASSING px.DOK)
order by px.ID;

-- [C1] XMLCast: atsevišķas skalāras vērtības - atcelto pasūtījumu ar summu virs 1000 EUR saraksts.
select XMLCast(XMLQuery('/pasutijums/@nr'             PASSING px.DOK RETURNING CONTENT) as number(6))     nr,
       XMLCast(XMLQuery('/pasutijums/datums'          PASSING px.DOK RETURNING CONTENT) as date)          datums,
       XMLCast(XMLQuery('/pasutijums/klients/uzvards' PASSING px.DOK RETURNING CONTENT) as varchar2(30))  uzvards,
       XMLCast(XMLQuery('/pasutijums/summa'           PASSING px.DOK RETURNING CONTENT) as number(10,2))  summa
from PASUTIJUMI_XML px
where XMLCast(XMLQuery('/pasutijums/@statuss' PASSING px.DOK RETURNING CONTENT) as varchar2(12)) = 'atcelts'
  and XMLCast(XMLQuery('/pasutijums/summa'    PASSING px.DOK RETURNING CONTENT) as number(10,2)) > 1000
order by nr;

-- [C2] XMLCast + grupēšana: pasūtījumu skaits, kopsumma un vidējā summa pa piegādes veidiem.
select XMLCast(XMLQuery('/pasutijums/piegade/@veids' PASSING px.DOK RETURNING CONTENT) as varchar2(10)) veids,
       count(*) skaits,
       sum(XMLCast(XMLQuery('/pasutijums/summa' PASSING px.DOK RETURNING CONTENT) as number(10,2))) kopsumma,
       round(avg(XMLCast(XMLQuery('/pasutijums/summa' PASSING px.DOK RETURNING CONTENT) as number(10,2))), 2) vid_summa
from PASUTIJUMI_XML px
group by XMLCast(XMLQuery('/pasutijums/piegade/@veids' PASSING px.DOK RETURNING CONTENT) as varchar2(10))
order by veids;
