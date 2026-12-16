#!/usr/bin/env python3
"""Testa datu ģenerators 4. praktiskajam darbam (tēma: viesnīcu tīkls).

Viens un tas pats datu modelis tiek izvadīts divos formātos:
  * XML  (atbilst xml/viesnica.xsd un xml/rezervacija.xsd)
  * JSON (atbilst json/viesnica.schema.json un json/rezervacija.schema.json)

Izvade (katalogs, ko norāda 1. arguments, noklusējumā ./work):
  viesnicas_xml.dat, rezervacijas_xml.dat     - SQL*Loader datu faili (ID|dokuments)
  viesnicas_json.dat, rezervacijas_json.dat   - SQL*Loader datu faili (ID|dokuments)
  viesnica2.xml/.json, viesnica3.xml/.json, rezervacija2.xml/.json,
  rezervacija3.xml/.json                      - atsevišķi faili BFILE/BLOB ievadei
Ģenerators ir deterministisks (fiksēts random.seed), tāpēc XML un JSON
tabulās nonāk identiski dati.
"""
import json
import os
import random
import sys
from datetime import date, timedelta
from xml.sax.saxutils import escape, quoteattr

N_VIESNICAS = 300
N_REZERVACIJAS = 30000

PILSETAS = [("Rīga", "LV-10", "Latvija"), ("Jūrmala", "LV-20", "Latvija"),
            ("Liepāja", "LV-34", "Latvija"), ("Daugavpils", "LV-54", "Latvija"),
            ("Cēsis", "LV-41", "Latvija"), ("Ventspils", "LV-36", "Latvija"),
            ("Sigulda", "LV-21", "Latvija"), ("Tallina", "EE-10", "Igaunija"),
            ("Viļņa", "LT-01", "Lietuva"), ("Kauņa", "LT-44", "Lietuva")]
IELAS = ["Brīvības iela", "Elizabetes iela", "Jūras iela", "Dzirnavu iela", "Lielā iela",
         "Skolas iela", "Rīgas iela", "Ostas iela", "Parka iela", "Kalēju iela"]
NOS_1 = ["Rīgas", "Baltijas", "Jūras", "Zelta", "Saules", "Meža", "Dzintara", "Ziemeļu",
         "Vecpilsētas", "Kurzemes", "Vidzemes", "Daugavas"]
NOS_2 = ["Pērle", "Rezidence", "Pils", "Nams", "Krasts", "Viesnīca", "Muiža", "Parks",
         "Osta", "Zvaigzne"]
TIPI = [("Ekonomiskais", 35, 2), ("Standarta", 60, 2), ("Komforta", 95, 3), ("Lukss", 190, 4)]
ERTIBAS = ["TV", "Wi-Fi", "Minibārs", "Seifs", "Balkons", "Kondicionieris", "Džakuzi", "Virtuve"]
PAKALPOJUMI = [("BRK", "Brokastis", 12.50), ("SPA", "SPA apmeklējums", 45.00),
               ("PRK", "Autostāvvieta", 15.00), ("TRF", "Lidostas transfērs", 30.00),
               ("VAK", "Vakariņas", 25.00), ("SPO", "Sporta zāle", 8.00)]
VARDI = ["Anna", "Jānis", "Pēteris", "Līga", "Kristaps", "Ilze", "Mārtiņš", "Elīna",
         "Andris", "Zane", "Oskars", "Laura", "Edgars", "Inese", "Roberts", "Agnese"]
UZVARDI = ["Bērziņš", "Kalniņa", "Ozols", "Liepa", "Kļaviņš", "Zariņa", "Krūmiņš", "Siliņa",
           "Jansons", "Vītola", "Smith", "Müller", "Tamm", "Kazlauskas", "Nowak", "Johansson"]
VALSTIS = ["Latvija", "Latvija", "Latvija", "Lietuva", "Igaunija", "Vācija", "Somija",
           "Zviedrija", "Polija", "Lielbritānija", "Norvēģija", "Francija"]
STATUSI = ["apstiprināta"] * 7 + ["gaida"] * 2 + ["atcelta"]


def gen_viesnica(i):
    pils, pind, valsts = random.choice(PILSETAS)
    zv = random.randint(2, 5)
    numuri = []
    n_num = random.randint(10, 40)
    nrs = set()
    for _ in range(n_num):
        stavs = random.randint(1, 8)
        nr = stavs * 100 + random.randint(1, 40)
        while nr in nrs:
            nr = stavs * 100 + random.randint(1, 40)
        nrs.add(nr)
        tips, bazes_cena, vietas = random.choice(TIPI)
        cena = round(bazes_cena * (0.7 + zv * 0.15) * random.uniform(0.85, 1.25), 2)
        ert = random.sample(ERTIBAS, random.randint(1, 5))
        numuri.append({"nr": nr, "tips": tips, "stavs": stavs, "vietas": vietas,
                       "cena": cena, "valuta": "EUR", "ertibas": ert})
    numuri.sort(key=lambda n: n["nr"])
    pak = [{"kods": k, "nosaukums": n, "cena": c}
           for (k, n, c) in random.sample(PAKALPOJUMI, random.randint(2, 6))]
    vid = "V%04d" % i
    return {
        "id": vid, "zvaigznes": zv,
        "nosaukums": "%s %s" % (random.choice(NOS_1), random.choice(NOS_2)),
        "adrese": {"iela": "%s %d" % (random.choice(IELAS), random.randint(1, 120)),
                   "pilseta": pils, "pasta_indekss": "%s%02d" % (pind, random.randint(1, 99)),
                   "valsts": valsts},
        "kontakti": {"telefoni": [{"tips": "reģistratūra", "numurs": "6%07d" % random.randint(0, 9999999)},
                                  {"tips": "rezervācijas", "numurs": "6%07d" % random.randint(0, 9999999)}],
                     "epasts": "info@viesnica%04d.lv" % i},
        "numuri": numuri,
        "pakalpojumi": pak,
    }


def gen_rezervacija(i, viesnicas):
    v = random.choice(viesnicas)
    num = random.choice(v["numuri"])
    ier = date(2026, 1, 1) + timedelta(days=random.randint(0, 364))
    naktis = random.randint(1, 10)
    izb = ier + timedelta(days=naktis)
    viesi = random.randint(1, num["vietas"])
    pak = []
    for p in random.sample(v["pakalpojumi"], random.randint(0, min(3, len(v["pakalpojumi"])))):
        pak.append({"kods": p["kods"], "daudzums": random.randint(1, naktis * viesi), "cena": p["cena"]})
    summa = round(num["cena"] * naktis + sum(p["cena"] * p["daudzums"] for p in pak), 2)
    vards, uzv = random.choice(VARDI), random.choice(UZVARDI)
    return {
        "id": "R%07d" % i, "statuss": random.choice(STATUSI),
        "viesnica_id": v["id"], "numura_nr": num["nr"],
        "klients": {"vards": vards, "uzvards": uzv, "valsts": random.choice(VALSTIS),
                    "epasts": "klients%d@epasts.lv" % i},
        "periods": {"ierasanas": ier.isoformat(), "izbrauksana": izb.isoformat(), "naktis": naktis},
        "viesu_skaits": viesi,
        "pakalpojumi": pak,
        "summa": summa, "valuta": "EUR",
    }


# ---------------- XML serializācija ----------------
def e(tag, text, **attrs):
    a = "".join(" %s=%s" % (k, quoteattr(str(v))) for k, v in attrs.items())
    return "<%s%s>%s</%s>" % (tag, a, escape(str(text)), tag)


def viesnica_xml(v, nl=""):
    p = []
    p.append('<viesnica id="%s" zvaigznes="%d">' % (v["id"], v["zvaigznes"]))
    p.append(e("nosaukums", v["nosaukums"]))
    a = v["adrese"]
    p.append("<adrese>" + e("iela", a["iela"]) + e("pilseta", a["pilseta"]) +
             e("pasta_indekss", a["pasta_indekss"]) + e("valsts", a["valsts"]) + "</adrese>")
    k = v["kontakti"]
    p.append("<kontakti>" + "".join(e("telefons", t["numurs"], tips=t["tips"]) for t in k["telefoni"]) +
             e("epasts", k["epasts"]) + "</kontakti>")
    p.append("<numuri>")
    for n in v["numuri"]:
        p.append('<numurs nr="%d" tips="%s" stavs="%d">' % (n["nr"], n["tips"], n["stavs"]) +
                 e("vietas", n["vietas"]) + e("cena", "%.2f" % n["cena"], valuta=n["valuta"]) +
                 "<ertibas>" + "".join(e("ertiba", x) for x in n["ertibas"]) + "</ertibas></numurs>")
    p.append("</numuri>")
    p.append("<pakalpojumi>" + "".join(e("pakalpojums", x["nosaukums"], kods=x["kods"], cena="%.2f" % x["cena"])
                                         for x in v["pakalpojumi"]) + "</pakalpojumi>")
    p.append("</viesnica>")
    return nl.join(p)


def rezervacija_xml(r, nl=""):
    k, per = r["klients"], r["periods"]
    p = ['<rezervacija id="%s" statuss="%s">' % (r["id"], r["statuss"]),
         e("viesnica_id", r["viesnica_id"]), e("numura_nr", r["numura_nr"]),
         "<klients>" + e("vards", k["vards"]) + e("uzvards", k["uzvards"]) + e("valsts", k["valsts"]) +
         e("epasts", k["epasts"]) + "</klients>",
         "<periods>" + e("ierasanas", per["ierasanas"]) + e("izbrauksana", per["izbrauksana"]) +
         e("naktis", per["naktis"]) + "</periods>",
         e("viesu_skaits", r["viesu_skaits"]),
         "<pakalpojumi>" + "".join(e("pakalpojums", "%.2f" % x["cena"], kods=x["kods"], daudzums=x["daudzums"])
                                    for x in r["pakalpojumi"]) + "</pakalpojumi>",
         e("summa", "%.2f" % r["summa"], valuta=r["valuta"]),
         "</rezervacija>"]
    return nl.join(p)


def pretty_xml(s):
    import xml.dom.minidom
    return xml.dom.minidom.parseString(s.encode("utf-8")).toprettyxml(indent="  ", encoding="UTF-8").decode("utf-8")


def jdump(o, pretty=False):
    if pretty:
        return json.dumps(o, ensure_ascii=False, indent=2)
    return json.dumps(o, ensure_ascii=False, separators=(",", ":"))


def parse_viesnica(path):
    """Nolasa redaktorā izveidoto parauga XML dokumentu un pārveido to datu modelī."""
    import xml.etree.ElementTree as ET
    r = ET.parse(path).getroot()
    a, k = r.find("adrese"), r.find("kontakti")
    return {
        "id": r.get("id"), "zvaigznes": int(r.get("zvaigznes")),
        "nosaukums": r.findtext("nosaukums"),
        "adrese": {t: a.findtext(t) for t in ("iela", "pilseta", "pasta_indekss", "valsts")},
        "kontakti": {"telefoni": [{"tips": t.get("tips"), "numurs": t.text} for t in k.findall("telefons")],
                     "epasts": k.findtext("epasts")},
        "numuri": [{"nr": int(n.get("nr")), "tips": n.get("tips"), "stavs": int(n.get("stavs")),
                    "vietas": int(n.findtext("vietas")), "cena": float(n.findtext("cena")),
                    "valuta": n.find("cena").get("valuta"),
                    "ertibas": [x.text for x in n.find("ertibas").findall("ertiba")]}
                   for n in r.find("numuri").findall("numurs")],
        "pakalpojumi": [{"kods": p.get("kods"), "nosaukums": p.text, "cena": float(p.get("cena"))}
                        for p in r.find("pakalpojumi").findall("pakalpojums")],
    }


def parse_rezervacija(path):
    import xml.etree.ElementTree as ET
    r = ET.parse(path).getroot()
    k, per = r.find("klients"), r.find("periods")
    return {
        "id": r.get("id"), "statuss": r.get("statuss"),
        "viesnica_id": r.findtext("viesnica_id"), "numura_nr": int(r.findtext("numura_nr")),
        "klients": {t: k.findtext(t) for t in ("vards", "uzvards", "valsts", "epasts")},
        "periods": {"ierasanas": per.findtext("ierasanas"), "izbrauksana": per.findtext("izbrauksana"),
                    "naktis": int(per.findtext("naktis"))},
        "viesu_skaits": int(r.findtext("viesu_skaits")),
        "pakalpojumi": [{"kods": p.get("kods"), "daudzums": int(p.get("daudzums")), "cena": float(p.text)}
                        for p in r.find("pakalpojumi").findall("pakalpojums")],
        "summa": float(r.findtext("summa")), "valuta": r.find("summa").get("valuta"),
    }


def main():
    out = sys.argv[1] if len(sys.argv) > 1 else "work"
    os.makedirs(out, exist_ok=True)
    random.seed(2026)
    here = os.path.dirname(os.path.abspath(__file__))
    xml_dir = os.path.join(here, "..", "xml")
    # 1. viesnīca un 1. rezervācija ir redaktorā izveidotie parauga dokumenti
    viesnicas = [parse_viesnica(os.path.join(xml_dir, "viesnica.xml"))]
    viesnicas += [gen_viesnica(i) for i in range(2, N_VIESNICAS + 1)]
    rezerv = [parse_rezervacija(os.path.join(xml_dir, "rezervacija.xml"))]
    rezerv += [gen_rezervacija(i, viesnicas) for i in range(2, N_REZERVACIJAS + 1)]
    if len(sys.argv) > 2:   # JSON parauga dokumentu izvade (10. uzdevums)
        jd = sys.argv[2]
        with open(os.path.join(jd, "viesnica.json"), "w", encoding="utf-8") as f:
            f.write(jdump(viesnicas[0], True) + "\n")
        with open(os.path.join(jd, "rezervacija.json"), "w", encoding="utf-8") as f:
            f.write(jdump(rezerv[0], True) + "\n")

    # Atsevišķi faili BFILE/BLOB ievades demonstrācijai (dokumenti Nr. 2 un 3)
    for obj, base in ((viesnicas[1], "viesnica2"), (viesnicas[2], "viesnica3"),
                      (rezerv[1], "rezervacija2"), (rezerv[2], "rezervacija3")):
        xml_s = viesnica_xml(obj) if base.startswith("viesnica") else rezervacija_xml(obj)
        with open(os.path.join(out, base + ".xml"), "w", encoding="utf-8") as f:
            f.write(pretty_xml(xml_s))
        with open(os.path.join(out, base + ".json"), "w", encoding="utf-8") as f:
            f.write(jdump(obj, True))

    # SQL*Loader datu faili: dokumenti Nr. 4..N (1. ievada ar tekstu, 2.-3. ar BFILE/BLOB)
    with open(os.path.join(out, "viesnicas_xml.dat"), "w", encoding="utf-8") as fx, \
            open(os.path.join(out, "viesnicas_json.dat"), "w", encoding="utf-8") as fj:
        for v in viesnicas[3:]:
            fx.write(viesnica_xml(v) + "\n")
            fj.write(v["id"] + "|" + jdump(v) + "\n")
    with open(os.path.join(out, "rezervacijas_xml.dat"), "w", encoding="utf-8") as fx, \
            open(os.path.join(out, "rezervacijas_json.dat"), "w", encoding="utf-8") as fj:
        for i, r in enumerate(rezerv[3:], start=4):
            fx.write("%d|%s\n" % (i, rezervacija_xml(r)))
            fj.write("%d|%s\n" % (i, jdump(r)))

    n_num = sum(len(v["numuri"]) for v in viesnicas)
    print("viesnicas=%d numuri=%d rezervacijas=%d" % (len(viesnicas), n_num, len(rezerv)))


if __name__ == "__main__":
    main()
