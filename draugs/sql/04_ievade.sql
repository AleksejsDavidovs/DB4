-- 04_ievade.sql : datu ievade XML un JSON tabulās, ievades laika mērīšana.
-- Produkti (300) tiek ievadīti no BLOB (faila saturs baitos), pasūtījumi (5000) - no teksta (CLOB).
-- Abos formātos tiek ievadīti tie paši dati (DATI pakete ģenerē identisku saturu).
set serveroutput on
declare
  t0 timestamp(6);
  function MS(t timestamp) return number is
  begin
    return round(extract(second from (systimestamp - t)) * 1000 + extract(minute from (systimestamp - t)) * 60000);
  end;
begin
  -- 1) BLOB variants: dokumenta teksts tiek pārvērsts baitos (UTF-8) un ielikts starptabulā DOK_FAILI,
  --    tad no BLOB tiek izveidots XMLType ar norādītu rakstzīmju kopu (nls_charset_id).
  for i in 1 .. 300 loop
    insert into DOK_FAILI values ('produkts_P' || lpad(i, 4, '0') || '.xml',
                                  utl_i18n.string_to_raw(DATI.PRODUKTS_XML(i), 'AL32UTF8'));
  end loop;
  t0 := systimestamp;
  insert into PRODUKTI_XML
  select XMLType(SATURS, nls_charset_id('AL32UTF8')) from DOK_FAILI;
  dbms_output.put_line('#;PRODUKTI_XML;blob;' || sql%rowcount || ';' || MS(t0));
  delete from DOK_FAILI;

  for i in 1 .. 300 loop
    insert into DOK_FAILI values ('produkts_P' || lpad(i, 4, '0') || '.json',
                                  utl_i18n.string_to_raw(DATI.PRODUKTS_JSON(i), 'AL32UTF8'));
  end loop;
  t0 := systimestamp;
  insert into PRODUKTI_JSON
  select json_value(SATURS, '$.kods'), JSON(SATURS) from DOK_FAILI;
  dbms_output.put_line('#;PRODUKTI_JSON;blob;' || sql%rowcount || ';' || MS(t0));
  delete from DOK_FAILI;
  commit;

  -- 2) Teksta variants: dokuments tiek ģenerēts kā CLOB un pārveidots par XMLType / JSON.
  --    Lai atdalītu ģenerēšanas laiku, vispirms tiek izmērīts tikai ģenerēšanas laiks.
  t0 := systimestamp;
  for i in 1 .. 5000 loop
    if length(DATI.PASUTIJUMS_XML(i)) = 0 then null; end if;
  end loop;
  dbms_output.put_line('#;GEN_XML;-;5000;' || MS(t0));
  t0 := systimestamp;
  for i in 1 .. 5000 loop
    if length(DATI.PASUTIJUMS_JSON(i)) = 0 then null; end if;
  end loop;
  dbms_output.put_line('#;GEN_JSON;-;5000;' || MS(t0));

  t0 := systimestamp;
  for i in 1 .. 5000 loop
    insert into PASUTIJUMI_XML values (i, 'teksts', XMLType(DATI.PASUTIJUMS_XML(i)));
  end loop;
  commit;
  dbms_output.put_line('#;PASUTIJUMI_XML;teksts;5000;' || MS(t0));

  t0 := systimestamp;
  for i in 1 .. 5000 loop
    insert into PASUTIJUMI_JSON values (i, 'teksts', JSON(DATI.PASUTIJUMS_JSON(i)));
  end loop;
  commit;
  dbms_output.put_line('#;PASUTIJUMI_JSON;teksts;5000;' || MS(t0));
end;
/
begin
  dbms_stats.gather_table_stats(user, 'PRODUKTI_XML');
  dbms_stats.gather_table_stats(user, 'PASUTIJUMI_XML');
  dbms_stats.gather_table_stats(user, 'PRODUKTI_JSON');
  dbms_stats.gather_table_stats(user, 'PASUTIJUMI_JSON');
end;
/
select 'PRODUKTI_XML' tabula, count(*) from PRODUKTI_XML union all
select 'PASUTIJUMI_XML', count(*) from PASUTIJUMI_XML union all
select 'PRODUKTI_JSON', count(*) from PRODUKTI_JSON union all
select 'PASUTIJUMI_JSON', count(*) from PASUTIJUMI_JSON;
