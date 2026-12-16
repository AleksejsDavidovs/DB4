#!/usr/bin/env python3
"""Ātrdarbības grafiki no reālajiem mērījumiem (results/*.csv)."""
import csv
import os

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

HERE = os.path.dirname(os.path.abspath(__file__))
RES = os.path.join(HERE, "..", "results")
OUT = os.path.join(HERE, "img")
os.makedirs(OUT, exist_ok=True)

XML_C, JSON_C = "#1a1a1a", "#bfbfbf"     # kategoriskie slotu 1 un 2 toņi
TXT, TXT2, GRID = "#000000", "#333333", "#e0e0e0"
plt.rcParams.update({"font.family": "Liberation Serif", "font.size": 9, "axes.edgecolor": "#bdbdbd",
                     "axes.labelcolor": TXT2, "xtick.color": TXT2, "ytick.color": TXT2,
                     "axes.spines.top": False, "axes.spines.right": False})
ORDER = ["T1", "T2", "Q1", "Q2", "C1", "C2"]


def read(name):
    with open(os.path.join(RES, name), encoding="utf-8") as f:
        return list(csv.DictReader(f))


def fnum(s):
    return float(s) if s not in ("", None) else 0.0


def fmt_ms(v):
    if v >= 1000:
        return "%.2f s" % (v / 1000)
    if v >= 100:
        return "%.0f ms" % v
    return "%.1f ms" % v


def atrdarbiba():
    k = {r["KODS"]: r for r in read("kopsavilkums.csv")}
    fig, axes = plt.subplots(2, 3, figsize=(10, 5.6))
    for ax, kods in zip(axes.flat, ORDER):
        r = k[kods]
        med = [fnum(r["XML_MED_MS"]), fnum(r["JSON_MED_MS"])]
        lo = [med[0] - fnum(r["XML_MIN_MS"]), med[1] - fnum(r["JSON_MIN_MS"])]
        hi = [fnum(r["XML_MAX_MS"]) - med[0], fnum(r["JSON_MAX_MS"]) - med[1]]
        bars = ax.bar([0, 1], med, width=0.55, color=[XML_C, JSON_C], edgecolor="black", linewidth=0.8, hatch=None,
                      yerr=[lo, hi], error_kw=dict(ecolor="#555555", capsize=3, lw=1))
        bars[1].set_hatch("//")
        ax.set_xticks([0, 1], ["XML\n" + r["XML_FUNKCIJA"], "JSON\n" + r["JSON_FUNKCIJA"]], fontsize=7.5)
        ax.set_title("%s  (XML/JSON = %.2f)" % (kods, fnum(r["ATTIECIBA_XML_JSON"])), fontsize=10, color=TXT, loc="left")
        ax.yaxis.grid(True, color=GRID, lw=0.8)
        ax.set_axisbelow(True)
        top = max(fnum(r["XML_MAX_MS"]), fnum(r["JSON_MAX_MS"]))
        ax.set_ylim(0, top * 1.22)
        mx = [fnum(r["XML_MAX_MS"]), fnum(r["JSON_MAX_MS"])]
        for b, v, m in zip(bars, med, mx):
            ax.text(b.get_x() + b.get_width() / 2, m + top * 0.03, fmt_ms(v), ha="center", va="bottom", fontsize=8.5, color=TXT)
        ax.set_ylabel("ms", fontsize=8)
    fig.suptitle("Vaicājumu izpildes laika mediāna (7 mērījumi; līnija: min-max)", fontsize=11, color=TXT, x=0.01, ha="left")
    fig.tight_layout(rect=(0, 0, 1, 0.95))
    fig.savefig(os.path.join(OUT, "atrdarbiba.png"), dpi=200)
    plt.close(fig)

    # Attiecība XML/JSON visiem vaicājumiem
    fig, ax = plt.subplots(figsize=(8, 2.9))
    vals = [fnum(k[x]["ATTIECIBA_XML_JSON"]) for x in ORDER]
    bars = ax.barh(range(len(ORDER)), vals, color="#7f7f7f", height=0.55, edgecolor="black", linewidth=0.8)
    ax.axvline(1, color="#555555", lw=1, ls="--")
    ax.text(1.05, len(ORDER) - 0.45, "vienāds ātrums (1,0)", fontsize=8, color=TXT2)
    ax.set_yticks(range(len(ORDER)), ["%s %s" % (x, k[x]["XML_FUNKCIJA"]) for x in ORDER])
    ax.invert_yaxis()
    for b, v in zip(bars, vals):
        ax.text(v + 0.1, b.get_y() + b.get_height() / 2, "%.2f×" % v, va="center", fontsize=8.5, color=TXT)
    ax.set_xlabel("XML mediānas laiks / JSON mediānas laiks (cik reizes XML lēnāks)")
    ax.xaxis.grid(True, color=GRID, lw=0.8)
    ax.set_axisbelow(True)
    ax.set_xlim(0, max(vals) * 1.15)
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, "attieciba.png"), dpi=200)
    plt.close(fig)


def ielade_un_izmers():
    il = {(r["FORMATS"], r["TABULA"].replace("_XML", "").replace("_JSON", "")): fnum(r["LAIKS_S"]) for r in read("ielades_laiki.csv")}
    iz = {r["TABULA"]: fnum(r["KOPA_MB"]) for r in read("izmeri.csv")}
    fig, axes = plt.subplots(1, 2, figsize=(10, 3.2))
    groups = ["VIESNICAS", "REZERVACIJAS"]
    labels = ["Viesnīcas (297 dok.)", "Rezervācijas (29 997 dok.)"]
    w = 0.36
    ax = axes[0]
    for i, (fmt, c) in enumerate((("XML", XML_C), ("JSON", JSON_C))):
        v = [il[(fmt, g)] for g in groups]
        b = ax.bar([x + (i - 0.5) * w for x in range(2)], v, w, color=c, edgecolor="black", linewidth=0.8, hatch=("" if fmt == "XML" else "//"), label=fmt)
        for bb, vv in zip(b, v):
            ax.text(bb.get_x() + bb.get_width() / 2, vv + 0.2, "%.2f s" % vv, ha="center", fontsize=8.5, color=TXT)
    ax.set_xticks(range(2), labels)
    ax.set_ylabel("sekundes")
    ax.set_title("SQL*Loader ielādes laiks", loc="left", fontsize=10, color=TXT)
    ax.legend(frameon=False, loc="upper left")
    ax.yaxis.grid(True, color=GRID, lw=0.8); ax.set_axisbelow(True)
    ax = axes[1]
    for i, (fmt, c) in enumerate((("XML", XML_C), ("JSON", JSON_C))):
        v = [iz["%s_%s" % (g, fmt)] for g in groups]
        b = ax.bar([x + (i - 0.5) * w for x in range(2)], v, w, color=c, edgecolor="black", linewidth=0.8, hatch=("" if fmt == "XML" else "//"), label=fmt)
        for bb, vv in zip(b, v):
            ax.text(bb.get_x() + bb.get_width() / 2, vv + 0.25, "%.2f MB" % vv, ha="center", fontsize=8.5, color=TXT)
    ax.set_xticks(range(2), labels)
    ax.set_ylabel("MB (tabula + LOB segmenti)")
    ax.set_title("Aizņemtā vieta datu bāzē", loc="left", fontsize=10, color=TXT)
    ax.legend(frameon=False, loc="upper left")
    ax.yaxis.grid(True, color=GRID, lw=0.8); ax.set_axisbelow(True)
    fig.tight_layout()
    fig.savefig(os.path.join(OUT, "ielade_izmers.png"), dpi=200)
    plt.close(fig)


if __name__ == "__main__":
    atrdarbiba()
    ielade_un_izmers()
    print("grafiki gatavi")
