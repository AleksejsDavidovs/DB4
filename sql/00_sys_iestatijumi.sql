-- 00. Sistēmas iestatījumi (izpilda SYS lietotājs plaggable datu bāzē FREEPDB1)
set echo on
set linesize 200 pagesize 100
whenever sqlerror continue

select banner_full from v$version;
select name, value from v$parameter
 where name in ('sga_target','pga_aggregate_target','cpu_count','db_block_size','compatible');

-- Katalogs, kurā glabājas XML/JSON faili un shēmas (konteinerā piemontēts kataloga work saturs)
create or replace directory XML_DIR as '/opt/oracle/xml_dati';
grant read, write on directory XML_DIR to DB4;

-- Tiesības lietotājam DB4
grant create session, create table, create view, create type, create procedure,
      create sequence, create synonym to DB4;
alter user DB4 quota unlimited on users;
-- Ātrdarbības mērījumiem: sesijas statistika (loģiskie lasījumi, CPU laiks)
grant select on sys.v_$mystat to DB4;
grant select on sys.v_$statname to DB4;
grant select on sys.v_$version to DB4;

select directory_name, directory_path from dba_directories where directory_name = 'XML_DIR';
exit
