#!/bin/bash
# Smoke test
docker exec ora bash -c 'which sqlplus sqlldr; echo "select banner_full from v\$version;" | sqlplus -s / as sysdba' | tee results/00_smoke.log
docker exec ora bash -c 'nproc; free -m; ls /opt/oracle/xml_dati /opt/oracle/rezultati' | tee -a results/00_smoke.log
