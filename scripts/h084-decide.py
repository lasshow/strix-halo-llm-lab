"""H-084: decide la promoción. Última línea: PROMOVER o NO PROMOVER <motivo>."""
import json, sys
f, vieja, nueva = sys.argv[1:]
R = {}
for l in open(f):
    d = json.loads(l); R.setdefault(d["modelo"], {})[d["build"][:8]] = d
motivos = []
for m, d in R.items():
    v, n = d.get(vieja[:8]), d.get(nueva[:8])
    if not v or not n: motivos.append(f"{m}: falta un brazo"); continue
    if n.get("error") or not n.get("ok"): motivos.append(f"{m}: la nueva falla ({n.get('error') or 'smoke'})"); continue
    if v.get("error"): print(f"{m}: la vieja falla, la nueva funciona"); continue
    for k in ("pp", "tg", "emb_por_s"):
        if k in v and k in n:
            ratio = n[k] / v[k]
            print(f"{m} {k}: {v[k]} -> {n[k]} ({(ratio - 1) * 100:+.1f} %)")
            if ratio < 0.97: motivos.append(f"{m} {k} {(ratio - 1) * 100:+.1f} %")
print("PROMOVER" if not motivos else "NO PROMOVER: " + "; ".join(motivos))
