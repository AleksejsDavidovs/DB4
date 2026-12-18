-- 00_sys.sql : vide un lietotāja tiesības (izpilda SYS, PDB FREEPDB1)
select banner_full from v$version;
select name, value from v$parameter where name in ('cpu_count','sga_target','pga_aggregate_target','compatible');
alter user DRAUGS quota unlimited on users;
grant create session, create table, create view, create procedure, create type, create sequence to DRAUGS;
