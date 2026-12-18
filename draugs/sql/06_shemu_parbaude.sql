-- 06_shemu_parbaude.sql : XSD un JSON shēmas darbības pārbaude ar nepareiziem dokumentiem (6.3. nodaļa).
-- Par pamatu ņemts 1. pasūtījums (DATI.PASUTIJUMS_XML(1) / PASUTIJUMS_JSON(1)), kurā tiek ievesta viena kļūda.
-- Visi mēģinājumi beigās tiek atcelti (rollback), tabulu saturs nemainās.

-- Parauga dokuments (tas pats, kas atskaites 4. nodaļā)
select DATI.PASUTIJUMS_XML(1) dok from dual;
select DATI.PASUTIJUMS_JSON(1) dok from dual;

-- 1) XML: statusa vērtība, kuras nav uzskaitījumā (gaidāma kļūda ORA-64464 / LSX-00290)
insert into PASUTIJUMI_XML values (900001, 'tests',
  XMLType(replace(DATI.PASUTIJUMS_XML(1), 'statuss="piegādāts"', 'statuss="pazudis"')));

-- 2) XML: elements datums pārvietots aiz elementa klients (xs:sequence nosaka secību; gaidāma kļūda)
insert into PASUTIJUMI_XML values (900002, 'tests',
  XMLType(replace(replace(DATI.PASUTIJUMS_XML(1), '<datums>2025-11-05</datums>', ''),
                  '</klients>', '</klients><datums>2025-11-05</datums>')));

-- 3) JSON: statusa vērtība, kuras nav enum sarakstā (gaidāma kļūda ORA-40875)
insert into PASUTIJUMI_JSON values (900003, 'tests',
  JSON(replace(DATI.PASUTIJUMS_JSON(1), '"statuss":"piegādāts"', '"statuss":"pazudis"')));

-- 4) JSON: lauks datums pārvietots aiz klients (JSON objektā lauku secībai nav nozīmes; gaidāms 1 row created)
insert into PASUTIJUMI_JSON values (900004, 'tests',
  JSON(replace(replace(DATI.PASUTIJUMS_JSON(1), ',"datums":"2025-11-05"', ''),
               ',"piegade":', ',"datums":"2025-11-05","piegade":')));

select ID, json_serialize(DOK returning varchar2(4000)) dok from PASUTIJUMI_JSON where ID = 900004;
rollback;
select count(*) testa_rindas from PASUTIJUMI_JSON where ID > 900000;
