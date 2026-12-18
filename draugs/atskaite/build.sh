#!/bin/bash
# Drauga atskaites DOCX: 1) būvē bez lappušu numuriem saturā, 2) nosaka virsrakstu lappuses no PDF, 3) būvē vēlreiz.
set -e
cd "$(dirname "$0")"
OUT=../DB4_praktiskais_darbs_Devids_Geks.docx
python3 make_ref.py ref.docx
python3 build_docx.py ref.docx
python3 postprocess.py $OUT
for pass in 1 2; do
  rm -rf pdf && mkdir pdf
  soffice --headless --convert-to pdf --outdir pdf $OUT > /dev/null 2>&1
  python3 - pdf/DB4_praktiskais_darbs_Devids_Geks.pdf > lapas.json <<'PY'
import json, subprocess, sys
f = sys.argv[1]
n = int([l for l in subprocess.run(["pdfinfo", f], capture_output=True, text=True).stdout.splitlines() if l.startswith("Pages")][0].split()[1])
heads = ["1. Darba uzdevums", "2. Ievads un darba vide", "3. Tabulu projektēšana XML dokumentu glabāšanai",
    "4. XML dokumenti, redaktors un shēmas", "5. Shēmu reģistrēšana un binārās XMLType tabulas",
    "6. Datu ievade XML tabulās", "7. XMLTable vaicājumi", "8. XMLQuery vaicājumi", "9. XMLCast vaicājumi",
    "10. XML datu izvadīšana relāciju datu veidā", "11. Relāciju datu izvadīšana XML formātā",
    "12. XML dokumenti JSON valodā", "13. JSON tabulas un datu ievade", "14. Datu izgūšana no JSON tabulām",
    "15. Ātrdarbības rezultātu apkopojošā tabula", "16. Papildu eksperimenti",
    "17. XML un JSON lietošanas salīdzinājums", "18. Secinājumi", "Pielikumi"]
res = {}
for pg in range(3, n + 1):
    txt = subprocess.run(["pdftotext", "-f", str(pg), "-l", str(pg), f, "-"], capture_output=True, text=True).stdout
    ls = [l.strip() for l in txt.splitlines()]
    for h in heads:
        if h not in res and h in ls:
            res[h] = pg
print(json.dumps(res, ensure_ascii=False))
PY
  cat lapas.json
  python3 build_docx.py ref.docx lapas.json
  python3 postprocess.py $OUT
done
rm -rf pdf && mkdir pdf && soffice --headless --convert-to pdf --outdir pdf $OUT > /dev/null 2>&1
pdfinfo pdf/*.pdf | grep Pages
