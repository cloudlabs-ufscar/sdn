#!/usr/bin/env python3
import csv
import statistics as st
import sys
from collections import defaultdict


def q(vals):
    vals = sorted(vals)
    med = st.median(vals)
    if len(vals) < 2:
        return med, med, med
    q1, _, q3 = st.quantiles(vals, n=4, method="inclusive")
    return med, q1, q3


def fmt(m):
    med, q1, q3 = m
    return f"{med:.0f} [{q1:.0f}-{q3:.0f}]"


def size_key(tag):
    digits = "".join(c for c in tag if c.isdigit())
    return (int(digits) if digits else 0, tag)


def load(path):
    with open(path) as f:
        return list(csv.DictReader(f))


def recompute(rows, path):
    ok = [r for r in rows if r["lflow_n"] == "1" and r["dpgroup_n"] == "1" and r["northd_n"] == "1"]
    g = defaultdict(list)
    for r in ok:
        g[(r["tag"], int(r["threads"]))].append(r)
    print(f"\n### recompute — {path}  (válidas {len(ok)}/{len(rows)})\n")
    print("| tag | thr | lflows | n | northd ms | lflow ms | dp_group ms | total ms | speedup lflow | speedup total | RSS MB |")
    print("|---|---|---|---|---|---|---|---|---|---|---|")
    base = {}
    for tag, t in sorted(g, key=lambda k: (size_key(k[0]), k[1])):
        rs = g[(tag, t)]
        col = lambda c: [float(r[c]) for r in rs]
        tot = [float(r["northd_ms"]) + float(r["lflow_ms"]) + float(r["dpgroup_ms"]) for r in rs]
        no, lf, dg, tt = q(col("northd_ms")), q(col("lflow_ms")), q(col("dpgroup_ms")), q(tot)
        rss = st.median(col("rss_kb")) / 1024
        if t == min(k[1] for k in g if k[0] == tag):
            base[tag] = (lf[0], tt[0])
        b = base[tag]
        print(f"| {tag} | {t} | {rs[0]['lflows']} | {len(rs)} | {fmt(no)} | {fmt(lf)} | {fmt(dg)} | {fmt(tt)} "
              f"| {b[0] / lf[0]:.2f}x | {b[1] / tt[0]:.2f}x | {rss:.0f} |")
    steal = [float(r["steal_pct"]) for r in rows if r.get("steal_pct")]
    if steal:
        print(f"\nsteal de CPU: mediana {st.median(steal):.2f}%, máximo {max(steal):.2f}%")


def startup(rows, path):
    g = defaultdict(list)
    for r in rows:
        g[(r["tag"], int(r["threads"]))].append(r)
    print(f"\n### startup (1º build após a partida) — {path}\n")
    print("| tag | thr | n | 1º lflow ms | 1º dp_group ms | recompute seguinte lflow ms | razão 1º/seguinte | t_ready ms | pico MB | amostras no 1º |")
    print("|---|---|---|---|---|---|---|---|---|---|")
    for tag, t in sorted(g, key=lambda k: (size_key(k[0]), k[1])):
        rs = g[(tag, t)]
        col = lambda c: [float(r[c]) for r in rs]
        fl, nl = q(col("first_lflow_ms")), q(col("next_lflow_ms"))
        nset = sorted({r["first_lflow_n"] for r in rs})
        print(f"| {tag} | {t} | {len(rs)} | {fmt(fl)} | {fmt(q(col('first_dpgroup_ms')))} | {fmt(nl)} "
              f"| {fl[0] / nl[0]:.2f} | {fmt(q(col('t_ready_ms')))} | {st.median(col('hwm_kb')) / 1024:.0f} | {','.join(nset)} |")


def failover(rows, path):
    g = defaultdict(list)
    for r in rows:
        g[(r["tag"], int(r["threads"]))].append(r)
    print(f"\n### failover (1º build do standby ao assumir) — {path}\n")
    print("| tag | thr | n | lflow no standby | t_active ms | 1º lflow ms | 1º dp_group ms | recompute seguinte lflow ms | razão 1º/seguinte |")
    print("|---|---|---|---|---|---|---|---|---|")
    for tag, t in sorted(g, key=lambda k: (size_key(k[0]), k[1])):
        rs = g[(tag, t)]
        col = lambda c: [float(r[c]) for r in rs]
        fl, nl = q(col("first_lflow_ms")), q(col("next_lflow_ms"))
        sb = sorted({r["standby_lflow_n"] for r in rs})
        print(f"| {tag} | {t} | {len(rs)} | {','.join(sb)} | {fmt(q(col('t_active_ms')))} | {fmt(fl)} "
              f"| {fmt(q(col('first_dpgroup_ms')))} | {fmt(nl)} | {fl[0] / nl[0]:.2f} |")


def main():
    if len(sys.argv) < 2:
        sys.exit("uso: resumo.py ARQUIVO.csv [ARQUIVO2.csv ...]")
    print("valores: mediana [q1-q3] em ms; speedup = mediana(threads mínimo) / mediana(threads)")
    for path in sys.argv[1:]:
        rows = load(path)
        if not rows:
            print(f"\n{path}: vazio")
            continue
        cols = rows[0].keys()
        if "standby_lflow_n" in cols:
            failover(rows, path)
        elif "first_lflow_ms" in cols:
            startup(rows, path)
        elif "lflow_ms" in cols:
            recompute(rows, path)
        else:
            print(f"\n{path}: formato não reconhecido")


if __name__ == "__main__":
    main()
