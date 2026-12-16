#!/bin/bash
# Visu 4. praktiskā darba skriptu izpilde Oracle konteinerā "ora".
# Rezultāti (izpildes protokoli) tiek saglabāti katalogā results/.
set -u
cd "$(dirname "$0")/.."
R=results
W=work
mkdir -p $R $W
rm -f $R/*.log $R/*.csv

# 1) Testa datu ģenerēšana un failu sagatavošana katalogam XML_DIR
python3 scripts/gen_data.py $W | tee $R/00_datu_generesana.log
cp xml/*.xml xml/*.xsd json/*.json $W/
mkdir -p $W/sql && cp sql/*.sql sql/*.ctl $W/sql/
chmod -R a+rwX $W $R

DX="docker exec -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 -w /opt/oracle/rezultati ora"
SYS="sys/Sys_Parole1@//localhost/FREEPDB1 as sysdba"
APP="DB4/Db4_Parole1@//localhost/FREEPDB1"

run_sql () {   # $1 = lietotājs, $2 = skripts, pārējie = parametri
  local who="$1"; local f="$2"; shift 2
  echo ">>> $f"
  echo "@/opt/oracle/xml_dati/sql/$f $*" | docker exec -i -e NLS_LANG=AMERICAN_AMERICA.AL32UTF8 \
      -w /opt/oracle/rezultati ora sqlplus -s -L "$who" > $R/${f%.sql}.log 2>&1
  grep -E "ORA-|SP2-|PLS-|LRM-" $R/${f%.sql}.log | head -20
}

run_ldr () {   # $1 = vadības fails (bez paplašinājuma); izvada laiku sekundēs
  local ctl="$1"
  local t0=$(date +%s.%N)
  $DX sqlldr userid="$APP" control=/opt/oracle/xml_dati/sql/$ctl.ctl \
      log=/opt/oracle/rezultati/sqlldr_$ctl.log bad=/opt/oracle/rezultati/sqlldr_$ctl.bad silent=header,feedback > /dev/null 2>&1
  local t1=$(date +%s.%N)
  echo "$t1 - $t0" | bc
}
rows_loaded () { grep -Eo "[0-9]+ Rows? successfully loaded" $R/sqlldr_$1.log | grep -Eo "^[0-9]+" || echo 0; }

$DX bash -c 'command -v sqlplus sqlldr; nproc; grep MemTotal /proc/meminfo' > $R/00_vide.log 2>&1
uname -a >> $R/00_vide.log; lscpu | grep -E "Model name|^CPU\(s\)" >> $R/00_vide.log

run_sql "$SYS" 00_sys_iestatijumi.sql
run_sql "$APP" 01_xml_shemas_un_tabulas.sql
run_sql "$APP" 02_xml_datu_ievade.sql
T_XV=$(run_ldr viesnicas_xml);     echo "sqlldr viesnicas_xml: $T_XV s"
T_XR=$(run_ldr rezervacijas_xml);  echo "sqlldr rezervacijas_xml: $T_XR s"
run_sql "$APP" 03_json_tabulas_un_ievade.sql
T_JV=$(run_ldr viesnicas_json);    echo "sqlldr viesnicas_json: $T_JV s"
T_JR=$(run_ldr rezervacijas_json); echo "sqlldr rezervacijas_json: $T_JR s"
N_XV=$(rows_loaded viesnicas_xml); N_XR=$(rows_loaded rezervacijas_xml)
N_JV=$(rows_loaded viesnicas_json); N_JR=$(rows_loaded rezervacijas_json)
echo "rindas: $N_XV $N_XR $N_JV $N_JR" | tee $R/00_sqlldr_kopsavilkums.log
echo "laiki:  $T_XV $T_XR $T_JV $T_JR" | tee -a $R/00_sqlldr_kopsavilkums.log

run_sql "$APP" 04_ielades_parbaude.sql $T_XV $T_XR $T_JV $T_JR $N_XV $N_XR $N_JV $N_JR
run_sql "$APP" 05a_xml_pamata_vaicajumi.sql
run_sql "$APP" 05_xml_vaicajumi.sql
run_sql "$APP" 06_xml_uz_relacijam.sql
run_sql "$APP" 07_relacijas_uz_xml.sql
run_sql "$APP" 08a_json_pamata_vaicajumi.sql
run_sql "$APP" 08_json_vaicajumi.sql
run_sql "$APP" 09a_merisanas_procedura.sql
run_sql "$APP" 09b_atrdarbiba.sql
run_sql "$APP" 09c_izpildes_plani.sql
run_sql "$APP" 09d_rezultatu_salidzinasana.sql
run_sql "$APP" 10_kopsavilkums.sql
run_sql "$APP" 11_eksports_csv.sql
ls -la $R
