-- =====================================================================
-- 09a. Ātrdarbības mērīšanas rīki (tabula + procedūras)
--   * katrs vaicājums tiek izpildīts ar DBMS_SQL, un tiek nolasītas
--     (fetch) VISAS rezultāta rindas un visas kolonas, tātad tiek
--     izmērīts pilns vaicājuma izpildes laiks servera pusē;
--   * laiks: SYSTIMESTAMP starpība milisekundēs;
--   * papildus: sesijas loģiskie lasījumi un CPU laiks no V$MYSTAT.
-- =====================================================================
set echo on
set define off
set linesize 200 pagesize 200
whenever sqlerror continue

begin
  execute immediate 'drop table ATRDARBIBAS_MERIJUMI purge';
exception when others then null;
end;
/

create table ATRDARBIBAS_MERIJUMI (
  ID                 number generated always as identity primary key,
  KODS               varchar2(5)    not null,   -- vaicājuma kods (T1, T2, Q1, Q2, C1, C2)
  VALODA             varchar2(4)    not null,   -- XML vai JSON
  FUNKCIJA           varchar2(40)   not null,   -- izmantotā SQL/XML vai SQL/JSON funkcija
  APRAKSTS           varchar2(200),
  MERIJUMA_NR        number(3)      not null,
  RINDAS             number         not null,   -- atgriezto rindu skaits
  LAIKS_MS           number(12,3)   not null,   -- izpildes laiks, ms
  CPU_MS             number(12,1),              -- CPU laiks, ms (V$MYSTAT, 10 ms precizitāte)
  LOGISKIE_LASIJUMI  number,                    -- session logical reads
  IZPILDITS          timestamp default systimestamp);

create or replace function SESIJAS_STAT(p_nos in varchar2) return number is
  v number;
begin
  select m.value into v
    from v$mystat m join v$statname s on s.statistic# = m.statistic#
   where s.name = p_nos;
  return v;
end;
/

-- Viena vaicājuma izpilde ar visu rindu nolasīšanu
create or replace procedure IZPILDIT_VAICAJUMU(
    p_sql    in  clob,
    p_rindas out number,
    p_ms     out number,
    p_cpu    out number,
    p_lr     out number) is
  c       integer;
  n       integer;
  cols    integer;
  d       dbms_sql.desc_tab2;
  v_str   varchar2(32767);
  v_clob  clob;
  t0      timestamp(9);
  t1      timestamp(9);
  lr0     number;
  cpu0    number;
  dif     interval day(2) to second(9);
begin
  lr0  := SESIJAS_STAT('session logical reads');
  cpu0 := SESIJAS_STAT('CPU used by this session');
  t0   := systimestamp;
  c := dbms_sql.open_cursor;
  dbms_sql.parse(c, p_sql, dbms_sql.native);
  dbms_sql.describe_columns2(c, cols, d);
  for i in 1 .. cols loop
    if d(i).col_type = dbms_sql.clob_type then
      dbms_sql.define_column(c, i, v_clob);
    else
      dbms_sql.define_column(c, i, v_str, 32767);
    end if;
  end loop;
  n := dbms_sql.execute(c);
  p_rindas := 0;
  while dbms_sql.fetch_rows(c) > 0 loop
    p_rindas := p_rindas + 1;
    for i in 1 .. cols loop
      if d(i).col_type = dbms_sql.clob_type then
        dbms_sql.column_value(c, i, v_clob);
      else
        dbms_sql.column_value(c, i, v_str);
      end if;
    end loop;
  end loop;
  dbms_sql.close_cursor(c);
  t1  := systimestamp;
  dif := t1 - t0;
  p_ms  := extract(day from dif) * 86400000 + extract(hour from dif) * 3600000
         + extract(minute from dif) * 60000 + extract(second from dif) * 1000;
  p_cpu := (SESIJAS_STAT('CPU used by this session') - cpu0) * 10;
  p_lr  := SESIJAS_STAT('session logical reads') - lr0;
exception
  when others then
    if dbms_sql.is_open(c) then dbms_sql.close_cursor(c); end if;
    raise;
end;
/

-- XML un JSON vaicājuma pāra mērīšana: iesildīšana + p_reizes mērījumi pārmaiņus
create or replace procedure MERIT_PARI(
    p_kods          in varchar2,
    p_xml_funkcija  in varchar2,
    p_json_funkcija in varchar2,
    p_apraksts      in varchar2,
    p_xml_sql       in clob,
    p_json_sql      in clob,
    p_reizes        in number default 7) is
  r number; ms number; cpu number; lr number;
  procedure viens(p_val varchar2, p_fn varchar2, p_sql clob, p_nr number) is
  begin
    IZPILDIT_VAICAJUMU(p_sql, r, ms, cpu, lr);
    if p_nr > 0 then
      insert into ATRDARBIBAS_MERIJUMI
        (KODS, VALODA, FUNKCIJA, APRAKSTS, MERIJUMA_NR, RINDAS, LAIKS_MS, CPU_MS, LOGISKIE_LASIJUMI)
      values (p_kods, p_val, p_fn, p_apraksts, p_nr, r, ms, cpu, lr);
      commit;
    end if;
    dbms_output.put_line(rpad(p_kods || ' ' || p_val, 10) || ' nr=' || p_nr ||
                         ' rindas=' || r || ' laiks_ms=' || round(ms, 1) ||
                         ' cpu_ms=' || cpu || ' lr=' || lr);
  end;
begin
  viens('XML',  p_xml_funkcija,  p_xml_sql,  0);   -- iesildīšana
  viens('JSON', p_json_funkcija, p_json_sql, 0);   -- iesildīšana
  for i in 1 .. p_reizes loop
    if mod(i, 2) = 1 then
      viens('XML',  p_xml_funkcija,  p_xml_sql,  i);
      viens('JSON', p_json_funkcija, p_json_sql, i);
    else
      viens('JSON', p_json_funkcija, p_json_sql, i);
      viens('XML',  p_xml_funkcija,  p_xml_sql,  i);
    end if;
  end loop;
end;
/
show errors
exit
