#!/bin/bash
# 12 intentos (temp 0,7) de los 4 ejercicios con verificador, en Strata y llama.cpp. Todo fuera del repo del lab.
cd ~/lab-review-20261225/qwen4-pc/strata; . ./pc.sh; D=$PWD/repite; rm -rf $D; mkdir -p $D; echo sin-clave > .k
LAB=~/strix-halo-llm-lab
LL='%USERPROFILE%\ia\llama-b13729\llama-server.exe -m %USERPROFILE%\ia\modelos\qwen4\Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf -c 131072 -np 1 --moe-cache-fit -ctk q8_0 -ctv q8_0 --spec-type draft-mtp --spec-draft-n-max 2 --cache-ram 512 -ctxcp 2 --jinja --host 127.0.0.1 --port 18080'
ST='%USERPROFILE%\AppData\Local\Strata\install\run-qwen4-35b-a3b-ud-iq4_xs.bat'
para(){ ps1 'foreach($p in 18080,18081){Get-NetTCPConnection -State Listen -LocalPort $p -EA SilentlyContinue|%{Stop-Process -Id $_.OwningProcess -Force}}; Get-Process strata,llama-server -EA SilentlyContinue | Stop-Process -Force' >/dev/null; }
corre(){ local n=$1 port=$2 cmd=$3; para; sleep 6
  $S -o ExitOnForwardFailure=yes -L $port:127.0.0.1:$port $H "$cmd" </dev/null > logs/rep-$n.log 2>&1 & local p=$!
  local ok=; for _ in $(seq 100); do curl -s -m 60 localhost:$port/v1/chat/completions -H 'Content-Type: application/json' -d '{"model":"qwen4-35b-a3b","messages":[{"role":"user","content":"hola"}],"max_tokens":4}' | grep -q '"choices"' && { ok=1; break; }; sleep 3; done
  echo "$(date +%T) $n listo=$ok"
  [ -n "$ok" ] && for i in $(seq 12); do LLAMA_MODEL=qwen4-35b-a3b timeout 400 python3 $LAB/scripts/bench-calidad.py --url http://127.0.0.1:$port --keyfile $PWD/.k --etiqueta $n-$i --salida $D/resp-$n-$i.json --solo C1,C4,C5,C6 --temp 0.7 --sin-razonamiento > $D/bat-$n-$i.txt 2>&1; done
  para; sleep 2; kill $p 2>/dev/null; wait $p 2>/dev/null; }
corre strata 18081 "$ST"; corre llama 18080 "$LL"
echo "$(date +%T) corrigiendo"
for n in strata llama; do for i in $(seq 12); do (cd $LAB && python3 scripts/verifica-codigo.py --etiqueta $n-$i --respuestas $D/resp-$n-$i.json --salida $D/verif-$n-$i.json --solo C1,C4,C5,C6 > $D/verif-$n-$i.txt 2>&1); done; done
python3 - "$D" <<'E'
import sys, re, glob, json, collections
D = sys.argv[1]
for n in ("strata", "llama"):
    c = collections.defaultdict(collections.Counter); tx = collections.defaultdict(set)
    for f in glob.glob(f"{D}/verif-{n}-*.txt"):
        for l in open(f):
            m = re.match(r"(C\d)\s+\[\w+\s*\]\s+(.*)", l)
            if m: c[m[1]][m[2].strip()] += 1
    for f in glob.glob(f"{D}/resp-{n}-*.json"):
        for k, v in json.load(open(f)).items(): tx[k].add(v.get("texto"))
    for k in sorted(c): print(n, k, dict(c[k]), "textos distintos", len(tx[k]))
E
echo "$(date +%T) FIN"
