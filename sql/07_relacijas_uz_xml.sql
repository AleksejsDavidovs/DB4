-- =====================================================================
-- 07. Relāciju datu izvadīšana XML formātā (9. uzdevums)
--     SQL/XML funkcijas XMLElement, XMLAttributes, XMLForest, XMLAgg,
--     XMLConcat, XMLSerialize, XMLRoot; objektu tips ar metodēm.
-- =====================================================================
set echo on
set define off
set linesize 220 pagesize 200 long 100000 longchunksize 100000
set trimspool on tab off
column XML format a200
column XML_DOKUMENTS format a200
column JSON_DOKUMENTS format a200
whenever sqlerror continue

-- 9.1. Viena rinda -> viens XML elements (XMLElement, XMLAttributes, XMLForest)
select XMLSerialize(CONTENT
         XMLElement("viesnica",
           XMLAttributes(v.ID as "id", v.ZVAIGZNES as "zvaigznes"),
           XMLForest(v.NOSAUKUMS as "nosaukums", v.PILSETA as "pilseta", v.EPASTS as "epasts"))
         AS CLOB) XML
  from VIESNICAS_REL v
 where v.ID <= 'V0003'
 order by v.ID;

-- 9.2. Hierarhisks dokuments: viesnīca ar tās numuriem (apakšvaicājums ar XMLAgg)
select XMLSerialize(DOCUMENT
         XMLRoot(
           XMLElement("viesnica",
             XMLAttributes(v.ID as "id", v.ZVAIGZNES as "zvaigznes"),
             XMLElement("nosaukums", v.NOSAUKUMS),
             XMLElement("adrese", XMLForest(v.IELA as "iela", v.PILSETA as "pilseta", v.VALSTS as "valsts")),
             XMLElement("numuri",
               (select XMLAgg(
                         XMLElement("numurs",
                           XMLAttributes(n.NR as "nr", n.TIPS as "tips"),
                           XMLForest(n.VIETAS as "vietas", n.CENA as "cena"))
                         order by n.NR)
                  from NUMURI_REL n
                 where n.VIESNICA_ID = v.ID))),
           VERSION '1.0')
         AS CLOB INDENT SIZE = 2) XML_DOKUMENTS
  from VIESNICAS_REL v
 where v.ID = 'V0001';

-- 9.3. Agregēts pārskats: pilsētas ar viesnīcu skaitu un rezervāciju summām
select XMLSerialize(DOCUMENT
         XMLElement("parskats",
           XMLAttributes(to_char(sysdate, 'YYYY-MM-DD') as "datums"),
           XMLAgg(
             XMLElement("pilseta",
               XMLAttributes(p.PILSETA as "nosaukums"),
               XMLForest(p.VIESNICU_SKAITS as "viesnicas",
                         p.REZERVACIJU_SKAITS as "rezervacijas",
                         p.KOPSUMMA as "ienemumi"))
             order by p.KOPSUMMA desc))
         AS CLOB INDENT SIZE = 2) XML_DOKUMENTS
  from (select v.PILSETA,
               count(distinct v.ID) VIESNICU_SKAITS,
               count(r.ID) REZERVACIJU_SKAITS,
               sum(r.SUMMA) KOPSUMMA
          from VIESNICAS_REL v
          left join REZERVACIJAS_REL r on r.VIESNICA_ID = v.ID and r.STATUSS = 'apstiprināta'
         group by v.PILSETA) p;

-- 9.4. XMLConcat: vairāku elementu apvienošana vienā fragmentā
select XMLSerialize(CONTENT
         XMLConcat(XMLElement("klients", r.VARDS || ' ' || r.UZVARDS),
                   XMLElement("periods", to_char(r.IERASANAS, 'YYYY-MM-DD') || ' - ' ||
                                         to_char(r.IZBRAUKSANA, 'YYYY-MM-DD')),
                   XMLElement("summa", r.SUMMA)) AS CLOB) XML
  from REZERVACIJAS_REL r
 where r.ID in ('R0000001','R0000002')
 order by r.ID;

-- 9.5. Objektu tips ar metodēm: numura objekts, kas pats sevi attēlo XML un JSON formātā
begin
  execute immediate 'drop type T_NUMURS force';
exception when others then null;
end;
/
create or replace type T_NUMURS as object (
  VIESNICA_ID varchar2(10),
  NR          number(4),
  TIPS        varchar2(20),
  VIETAS      number(2),
  CENA        number(8,2),
  member function CENA_AR_PVN return number,        -- cena ar 12 % PVN (izmitināšana)
  member function KA_XML return XMLType,             -- objekts -> XML elements
  member function KA_JSON return varchar2            -- objekts -> JSON objekts
);
/
create or replace type body T_NUMURS as
  member function CENA_AR_PVN return number is
  begin
    return round(CENA * 1.12, 2);
  end;
  member function KA_XML return XMLType is
    v XMLType;
  begin
    select XMLElement("numurs",
             XMLAttributes(SELF.VIESNICA_ID as "viesnica", SELF.NR as "nr", SELF.TIPS as "tips"),
             XMLForest(SELF.VIETAS as "vietas", SELF.CENA as "cena", SELF.CENA_AR_PVN() as "cena_ar_pvn"))
      into v from dual;
    return v;
  end;
  member function KA_JSON return varchar2 is
    v varchar2(4000);
  begin
    select JSON_OBJECT('viesnica' value SELF.VIESNICA_ID, 'nr' value SELF.NR, 'tips' value SELF.TIPS,
                       'vietas' value SELF.VIETAS, 'cena' value SELF.CENA,
                       'cena_ar_pvn' value SELF.CENA_AR_PVN())
      into v from dual;
    return v;
  end;
end;
/
show errors

select XMLSerialize(CONTENT T_NUMURS(n.VIESNICA_ID, n.NR, n.TIPS, n.VIETAS, n.CENA).KA_XML() AS CLOB) XML,
       T_NUMURS(n.VIESNICA_ID, n.NR, n.TIPS, n.VIETAS, n.CENA).KA_JSON() JSON_DOKUMENTS
  from NUMURI_REL n
 where n.VIESNICA_ID = 'V0001'
 order by n.NR;

-- Objektu skats: relāciju rindas kā objekti; XML dokuments no objektu kolekcijas
create or replace view V_NUMURI_OBJ of T_NUMURS with object identifier (VIESNICA_ID, NR) as
  select n.VIESNICA_ID, n.NR, n.TIPS, n.VIETAS, n.CENA from NUMURI_REL n;

select XMLSerialize(DOCUMENT
         XMLElement("numuri", XMLAttributes('V0002' as "viesnica"),
           XMLAgg(value(o).KA_XML() order by o.NR))
         AS CLOB INDENT SIZE = 2) XML_DOKUMENTS
  from V_NUMURI_OBJ o
 where o.VIESNICA_ID = 'V0002' and o.TIPS = 'Lukss';
exit
