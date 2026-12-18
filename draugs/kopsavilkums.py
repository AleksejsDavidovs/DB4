"""Mērījumu kopsavilkums no 09_merijumi.log un 10_papildu.log rindām '#;KODS;NR;MS;RINDAS;KONTROLSUMMA'."""
import re, sys, statistics
from pathlib import Path

R = Path(sys.argv[1])

def nolasit(f):
    rindas = []
    for l in (R / f).read_text(encoding="utf-8", errors="replace").splitlines():
        m = re.match(r"#;([A-Z0-9]+);(\d+);([\d.]+);(\d+);(\d+)$", l.strip())
        if m:
            rindas.append((m[1], int(m[2]), float(m[3]), int(m[4]), m[5]))
    return rindas

def tabula(rindas, virsraksts):
    print(virsraksts)
    # pirmā izpilde = pirmā rinda katram kodam, atkārtojumi = pārējās
    kodi = list(dict.fromkeys(k for k, *_ in rindas))
    dati = {k: [r for r in rindas if r[0] == k] for k in kodi}
    print(f"{'kods':6} {'pirmā':>9} {'mērījumi (ms)':40} {'vid.':>9} {'med.':>9} {'min':>9} {'max':>9} {'rindas':>7} kontrolsumma")
    for k in kodi:
        v = dati[k]
        atk = [x[2] for x in v[1:]]
        if not atk:
            atk = [x[2] for x in v]
        print(f"{k:6} {v[0][2]:9.2f} {' '.join(f'{x:.2f}' for x in atk):40} {statistics.mean(atk):9.2f} "
              f"{statistics.median(atk):9.2f} {min(atk):9.2f} {max(atk):9.2f} {v[0][3]:7d} {v[0][4]}")
    return {k: dati[k] for k in kodi}

d = tabula(nolasit("09_merijumi.log"), "== 09_merijumi: 1 pirmā izpilde + 5 atkārtojumi ==")
print()
print("== XML/JSON attiecība (5 atkārtojumu vidējais) un rezultātu sakritība ==")
for x, j in [("T1","JT1"),("T2","JT2"),("Q1","JQ1"),("Q2","JQ2"),("C1","JC1"),("C2","JC2")]:
    if x in d and j in d:
        mx = statistics.mean(r[2] for r in d[x][1:]); mj = statistics.mean(r[2] for r in d[j][1:])
        print(f"{x}/{j}: XML {mx:.2f} ms, JSON {mj:.2f} ms, XML/JSON {mx/mj:.2f}x, "
              f"rindas {d[x][0][3]}/{d[j][0][3]}, kontrolsumma {'sakrīt' if d[x][0][4] == d[j][0][4] else 'atšķiras'}")
print()
p = nolasit("10_papildu.log")
tabula([r for r in p if r[0] in ("T2B", "JT2B", "XA", "T2E")], "== 10_papildu: T2 pārrakstīšana ==")
print()
tabula([r for r in p if r[0] in ("C1", "JC1", "C2", "JC2")], "== 10_papildu: ar indeksiem (1 pirmā + 5) ==")
