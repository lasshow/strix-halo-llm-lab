#!/bin/bash
# NemoChonk Compact (Strata 0.1.96) en la 4070 Ti Super: velocidad (banco3, mismo que el A/B de Qwen4) + 12x calidad C1,C4,C5,C6.
set -u; cd ~/lab-review-20261225/nemochonk-pc; . ./pc.sh
LAB=~/strix-halo-llm-lab; echo sin-clave > .k
ram(){ ps1 '$x=99999;$f=(Get-Date).AddMinutes(90);while((Get-Date) -lt $f -and (Get-NetTCPConnection -State Listen -LocalPort 18082 -EA SilentlyContinue)){$a=[int]((Get-CimInstance Win32_PerfRawData_PerfOS_Memory).AvailableBytes/1MB);if($a -lt $x){$x=$a};Start-Sleep 2};"$x"'; }
ram > logs/ram.txt & R=$!
echo "$(date +%T) velocidad"
MODELO=nemochonk ESFUERZO=low timeout 3000 python3 -u banco3.py nemochonk 18082 > velocidad.jsonl 2> logs/velocidad.err; echo "velocidad rc=$?"
echo "$(date +%T) calidad"
D=$PWD/repite; rm -rf $D; mkdir -p $D
for i in $(seq 12); do LLAMA_MODEL=nemochonk ESFUERZO=low timeout 1200 python3 bench-calidad.py --url http://127.0.0.1:18082 --keyfile $PWD/.k --etiqueta nc-$i --salida $D/resp-nc-$i.json --solo C1,C4,C5,C6 --temp 0.7 --sin-razonamiento --max-tokens 8192 > $D/bat-nc-$i.txt 2>&1; echo "$(date +%T) intento $i rc=$?"; done
for i in $(seq 12); do (cd $LAB && python3 scripts/verifica-codigo.py --etiqueta nc-$i --respuestas $D/resp-nc-$i.json --salida $D/verif-nc-$i.json --solo C1,C4,C5,C6 > $D/verif-nc-$i.txt 2>&1); done
python3 - "$D" <<'E'
import sys, re, glob, collections
c = collections.defaultdict(collections.Counter)
for f in glob.glob(f"{sys.argv[1]}/verif-nc-*.txt"):
    for l in open(f):
        m = re.match(r"(C\d)\s+\[\w+\s*\]\s+(.*)", l)
        if m: c[m[1]][m[2].strip()] += 1
for k in sorted(c): print("nemochonk", k, dict(c[k]))
E
python3 - <<'E'
import json, statistics as s, collections
r = collections.defaultdict(list)
for l in open("velocidad.jsonl"):
    d = json.loads(l); r[d["tipo"]].append(d)
for t in ("codigo","prosa","json","largo30k","largo100k"):
    v = r[t]
    if v: print(t, "tg", s.median(d["tg"] for d in v), [d["tg"] for d in v], "ttft", s.median(d["ttft_s"] for d in v), "pp", s.median(d["pp"] for d in v), "prompt", v[0]["prompt"], "ok", [d.get("aguja", d["ok"]) for d in v], "razona", max(d["razona"] for d in v))
E
echo "RAM libre minima durante la prueba: $(cat logs/ram.txt 2>/dev/null) MB (la sonda sigue hasta que se pare el servidor)"
echo "$(date +%T) FIN"
