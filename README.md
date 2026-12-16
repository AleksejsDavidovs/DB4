# 4. praktiskais darbs: XML un JSON datu glabāšana Oracle datu bāzē

**Atskaite (PDF):** [Atskaite_4_PD_XML_JSON.pdf](Atskaite_4_PD_XML_JSON.pdf)

Tēma: viesnīcu tīkls (viesnīcas un rezervācijas). Oracle AI Database 26ai Free (Docker, GitHub Actions).

| Katalogs | Saturs |
|---|---|
| `xml/` | XML dokumenti, Trang ģenerētās un precizētās XSD shēmas |
| `json/` | JSON dokumenti un JSON shēmas (genson + precizētas) |
| `sql/` | Visi SQL skripti un SQL*Loader vadības faili (izpildes secība – `scripts/run_all.sh`) |
| `scripts/` | Datu ģenerators, vaicājumu definīcijas, palaišanas skripts |
| `results/` | Reālie Oracle izpildes protokoli un mērījumu CSV |
| `report/` | Diagrammu, grafiku un atskaites ģenerēšana |

Atkārtošana: darbplūsma `.github/workflows/oracle.yml` (palaiž Oracle konteineru un `scripts/run_all.sh`),
pēc tam `python3 report/diagrammas.py && python3 report/grafiki.py && python3 report/build_report.py --pdf`.
