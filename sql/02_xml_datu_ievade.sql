-- =====================================================================
-- 02. Datu ievade XML tabulās (4. uzdevums)
--     a) tekstveida ievade (XML dokuments kā teksta literālis)
--     b) ievade no faila ar BFILE (bfilename)
--     c) ievade caur lielo objektu BLOB
--     d) masveida ievade ar SQL*Loader (skat. viesnicas_xml.ctl, rezervacijas_xml.ctl)
-- =====================================================================
set echo on
set define off
set linesize 220 pagesize 200 long 20000 longchunksize 20000
set sqlblanklines on
set trimspool on tab off
whenever sqlerror continue

-- ---------------------------------------------------------------------
-- 4a. Tekstveida ievade: XML dokuments tiek norādīts kā simbolu virkne
-- ---------------------------------------------------------------------
insert into VIESNICAS_XML values (XMLType('
<viesnica id="V0001" zvaigznes="4">
  <nosaukums>Rīgas Pērle</nosaukums>
  <adrese>
    <iela>Brīvības iela 10</iela>
    <pilseta>Rīga</pilseta>
    <pasta_indekss>LV-1010</pasta_indekss>
    <valsts>Latvija</valsts>
  </adrese>
  <kontakti>
    <telefons tips="reģistratūra">67000001</telefons>
    <telefons tips="rezervācijas">67000002</telefons>
    <epasts>info@rigasperle.lv</epasts>
  </kontakti>
  <numuri>
    <numurs nr="101" tips="Standarta" stavs="1">
      <vietas>2</vietas>
      <cena valuta="EUR">75.00</cena>
      <ertibas>
        <ertiba>TV</ertiba>
        <ertiba>Wi-Fi</ertiba>
      </ertibas>
    </numurs>
    <numurs nr="205" tips="Komforta" stavs="2">
      <vietas>2</vietas>
      <cena valuta="EUR">110.00</cena>
      <ertibas>
        <ertiba>TV</ertiba>
        <ertiba>Wi-Fi</ertiba>
        <ertiba>Minibārs</ertiba>
      </ertibas>
    </numurs>
    <numurs nr="501" tips="Lukss" stavs="5">
      <vietas>4</vietas>
      <cena valuta="EUR">240.00</cena>
      <ertibas>
        <ertiba>TV</ertiba>
        <ertiba>Wi-Fi</ertiba>
        <ertiba>Minibārs</ertiba>
        <ertiba>Džakuzi</ertiba>
      </ertibas>
    </numurs>
  </numuri>
  <pakalpojumi>
    <pakalpojums kods="BRK" cena="12.50">Brokastis</pakalpojums>
    <pakalpojums kods="SPA" cena="45.00">SPA apmeklējums</pakalpojums>
    <pakalpojums kods="PRK" cena="15.00">Autostāvvieta</pakalpojums>
  </pakalpojumi>
</viesnica>
'));

insert into REZERVACIJAS_XML (ID, IELADES_VEIDS, DOKUMENTS) values (1, 'TEKSTS', XMLType('
<rezervacija id="R0000001" statuss="apstiprināta">
  <viesnica_id>V0001</viesnica_id>
  <numura_nr>205</numura_nr>
  <klients>
    <vards>Anna</vards>
    <uzvards>Bērziņa</uzvards>
    <valsts>Latvija</valsts>
    <epasts>anna.berzina@epasts.lv</epasts>
  </klients>
  <periods>
    <ierasanas>2026-03-12</ierasanas>
    <izbrauksana>2026-03-15</izbrauksana>
    <naktis>3</naktis>
  </periods>
  <viesu_skaits>2</viesu_skaits>
  <pakalpojumi>
    <pakalpojums kods="BRK" daudzums="6">12.50</pakalpojums>
    <pakalpojums kods="SPA" daudzums="2">45.00</pakalpojums>
  </pakalpojumi>
  <summa valuta="EUR">495.00</summa>
</rezervacija>
'));
commit;

-- ---------------------------------------------------------------------
-- 4b. Ievade no ārēja faila ar BFILE (fails glabājas katalogā XML_DIR)
-- ---------------------------------------------------------------------
insert into VIESNICAS_XML
  values (XMLType(bfilename('XML_DIR', 'viesnica2.xml'), nls_charset_id('AL32UTF8')));

insert into REZERVACIJAS_XML (ID, IELADES_VEIDS, DOKUMENTS)
  values (2, 'BFILE', XMLType(bfilename('XML_DIR', 'rezervacija2.xml'), nls_charset_id('AL32UTF8')));
commit;

-- ---------------------------------------------------------------------
-- 4c. Ievade caur lielo objektu BLOB:
--     1) faila saturs tiek ielādēts BLOB kolonā (DBMS_LOB.LOADBLOBFROMFILE);
--     2) no BLOB tiek izveidota XMLType instance un ievietota tabulā.
-- ---------------------------------------------------------------------
create or replace procedure IELADET_BLOB(p_fails in varchar2) is
  v_blob   BLOB;
  v_bfile  BFILE := bfilename('XML_DIR', p_fails);
  v_dest   integer := 1;
  v_src    integer := 1;
begin
  delete from XML_FAILI where FAILS = p_fails;
  insert into XML_FAILI (FAILS, SATURS) values (p_fails, empty_blob())
    returning SATURS into v_blob;
  dbms_lob.fileopen(v_bfile, dbms_lob.file_readonly);
  dbms_lob.loadblobfromfile(v_blob, v_bfile, dbms_lob.lobmaxsize, v_dest, v_src);
  dbms_lob.fileclose(v_bfile);
end;
/

begin
  IELADET_BLOB('viesnica3.xml');
  IELADET_BLOB('rezervacija3.xml');
  commit;
end;
/

select FAILS, dbms_lob.getlength(SATURS) BAITI from XML_FAILI order by FAILS;

insert into VIESNICAS_XML
  select XMLType(SATURS, nls_charset_id('AL32UTF8')) from XML_FAILI where FAILS = 'viesnica3.xml';

insert into REZERVACIJAS_XML (ID, IELADES_VEIDS, DOKUMENTS)
  select 3, 'BLOB', XMLType(SATURS, nls_charset_id('AL32UTF8')) from XML_FAILI where FAILS = 'rezervacija3.xml';
commit;

-- ---------------------------------------------------------------------
-- Shēmas ierobežojuma pārbaude: dokuments ar nederīgu vērtību
-- (zvaigznes="7", shēmā atļauts 1..5) netiek pieņemts
-- ---------------------------------------------------------------------
insert into VIESNICAS_XML values (XMLType('<viesnica id="V9999" zvaigznes="7"><nosaukums>Kļūdaina</nosaukums><adrese><iela>Iela 1</iela><pilseta>Rīga</pilseta><pasta_indekss>LV-1000</pasta_indekss><valsts>Latvija</valsts></adrese><kontakti><telefons tips="x">1</telefons><epasts>a@b.lv</epasts></kontakti><numuri><numurs nr="1" tips="Standarta" stavs="1"><vietas>1</vietas><cena valuta="EUR">1</cena><ertibas/></numurs></numuri><pakalpojumi/></viesnica>'));
rollback;

-- Pārbaude
select count(*) VIESNICU_SKAITS from VIESNICAS_XML;
select IELADES_VEIDS, count(*) SKAITS from REZERVACIJAS_XML group by IELADES_VEIDS order by 1;
select XMLSerialize(DOCUMENT OBJECT_VALUE AS CLOB INDENT SIZE = 2) VIESNICA
  from VIESNICAS_XML v
 where XMLExists('/viesnica[@id="V0001"]' PASSING v.OBJECT_VALUE);
select ID, IELADES_VEIDS, XMLSerialize(DOCUMENT DOKUMENTS AS CLOB INDENT SIZE = 2) REZERVACIJA
  from REZERVACIJAS_XML where ID <= 3 order by ID;
exit
