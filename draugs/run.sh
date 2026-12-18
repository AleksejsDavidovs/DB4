#!/bin/bash
# Drauga 4. praktiskā darba skriptu izpilde Oracle konteinerā "ora2" + SQL*Loader ievade.
# Izpildes protokoli tiek saglabāti katalogā draugs/rezultati/.
set -u
cd "$(dirname "$0")"
R=rezultati
W=work
mkdir -p $R $W
rm -f $R/*
mkdir -p $W/sql && cp sql/*.sql sql/*.ctl $W/sql/
chmod -R a+rwX $W $R

SYS="sys/Sys_Parole1@//localhost/FREEPDB1 as sysdba"
APP="DRAUGS/Draugs_Parole1@//localhost/FREEPDB1"
DX="docker exec -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 -w /opt/oracle/rezultati ora2"

run_sql () {   # $1 = lietotājs, $2 = skripts
  local who="$1"; local f="$2"
  echo ">>> $f"
  printf '%s\n' "set echo on" "set define off" "set sqlblanklines on" \
    "set serveroutput on size unlimited format wrapped" \
    "set linesize 250 pagesize 200 long 100000 longchunksize 100000 trimout on tab off" \
    "whenever sqlerror continue" "@/opt/oracle/dati/sql/$f" "exit" \
    | docker exec -i -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 -w /opt/oracle/rezultati ora2 sqlplus -L "$who" > $R/${f%.sql}.log 2>&1
  grep -E "ORA-|SP2-|PLS-|LSX-" $R/${f%.sql}.log | head -10
}

# Dokumentu paraugu pārbaude pret shēmām (xmllint, Python jsonschema)
{
  for d in produkts_P0007:produkts pasutijums_100001:pasutijums; do
    f=${d%%:*}; s=${d##*:}
    xmllint --noout --schema dokumenti/$s.xsd dokumenti/$f.xml 2>&1
  done
  python3 - <<'PY'
import json, jsonschema
for f, s in [("produkts_P0007", "produkts"), ("pasutijums_100001", "pasutijums")]:
    jsonschema.validate(json.load(open(f"dokumenti/{f}.json")), json.load(open(f"dokumenti/{s}.schema.json")))
    print(f"dokumenti/{f}.json validates ({s}.schema.json)")
PY
} > $R/00_dokumentu_validacija.log 2>&1
cat $R/00_dokumentu_validacija.log

{ $DX bash -c 'nproc; grep MemTotal /proc/meminfo'; lscpu | grep -E "Model name|^CPU\(s\)"; } > $R/00_vide.log 2>&1

run_sql "$SYS" 00_sys.sql
run_sql "$APP" 01_shemas.sql
run_sql "$APP" 02_tabulas.sql
run_sql "$APP" 03_generators.sql
run_sql "$APP" 04_ievade.sql
run_sql "$APP" 05_xml_vaicajumi.sql
run_sql "$APP" 06_shemu_parbaude.sql
run_sql "$APP" 07_json_vaicajumi.sql
run_sql "$APP" 08_transformacijas.sql
run_sql "$APP" 09_merijumi.sql
run_sql "$APP" 11_izpildes_plani.sql
run_sql "$APP" 12_izmeri.sql

# SQL*Loader: datu faili no tā paša ģeneratora, tabulas ar to pašu shēmu, ielāde ar laika mērīšanu
run_sql "$APP" 13_sqlldr_tabulas.sql
run_sql "$APP" 13b_datu_faili.sql
wc -l $W/pasutijumi_xml.dat $W/pasutijumi_json.dat | tee $R/13_datu_faili.txt
ls -l $W/pasutijumi_*.dat >> $R/13_datu_faili.txt
for f in xml json; do
  t0=$(date +%s.%N)
  $DX sqlldr userid="$APP" control=/opt/oracle/dati/sql/pasutijumi_$f.ctl \
     log=/opt/oracle/rezultati/sqlldr_pasutijumi_$f.log bad=/opt/oracle/rezultati/sqlldr_pasutijumi_$f.bad \
     silent=header,feedback > /dev/null 2>&1
  t1=$(date +%s.%N)
  echo "sqlldr pasutijumi_$f: $(echo "$t1 - $t0" | bc) s" | tee -a $R/13_sqlldr_laiki.txt
done
run_sql "$APP" 14_sqlldr_parbaude.sql

# Papildu eksperimenti (indeksi tiek izveidoti un izdzēsti) - pēdējie
run_sql "$APP" 10_papildu.sql

python3 kopsavilkums.py $R > $R/15_kopsavilkums.txt
cat $R/15_kopsavilkums.txt
ls -la $R
