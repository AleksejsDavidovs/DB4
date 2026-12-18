-- 14_sqlldr_parbaude.sql : SQL*Loader ievades rezultāta pārbaude.
-- Rindu skaits un tas, vai ar SQL*Loader ievadītie dokumenti sakrīt ar 6.2. nodaļā (teksts) ievadītajiem.
select 'PASUTIJUMI_XML_SL' tabula, count(*) rindas from PASUTIJUMI_XML_SL union all
select 'PASUTIJUMI_JSON_SL', count(*) from PASUTIJUMI_JSON_SL;

-- Atšķirīgo dokumentu skaits (salīdzina serializētu saturu pēc ID); gaidāms 0
select count(*) xml_atskiras
from PASUTIJUMI_XML a join PASUTIJUMI_XML_SL b on a.ID = b.ID
where XMLSerialize(DOCUMENT a.DOK as varchar2(4000)) <> XMLSerialize(DOCUMENT b.DOK as varchar2(4000));
select count(*) json_atskiras
from PASUTIJUMI_JSON a join PASUTIJUMI_JSON_SL b on a.ID = b.ID
where json_serialize(a.DOK returning varchar2(4000)) <> json_serialize(b.DOK returning varchar2(4000));

-- Tabulas pēc pārbaudes izdzēstas (lai nepaliktu dubulti dati)
drop table PASUTIJUMI_XML_SL purge;
drop table PASUTIJUMI_JSON_SL purge;
