#!/bin/bash
# A/B llama.cpp b13729 (config del lanzador) contra Strata 0.1.94 en la 4070 Ti Super. Rondas alternas.
set -u
cd ~/lab-review-20261225/qwen4-pc/strata; . ./pc.sh
R=ab.jsonl; : > $R; rm -f textos-*.jsonl; mkdir -p logs
para(){ ps1 'foreach($p in 18080,18081){Get-NetTCPConnection -State Listen -LocalPort $p -EA SilentlyContinue|%{Stop-Process -Id $_.OwningProcess -Force}}; Get-Process strata,llama-server -EA SilentlyContinue | Stop-Process -Force' >/dev/null; }
estado(){ ps1 '$m=Get-CimInstance Win32_PerfRawData_PerfOS_Memory;"ram_disp_MB=$([int]($m.AvailableBytes/1MB)) vram=$(nvidia-smi --query-gpu=memory.used --format=csv,noheader)"'; }
LL='%USERPROFILE%\ia\llama-b13729\llama-server.exe -m %USERPROFILE%\ia\modelos\qwen4\Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf -c 131072 -np 1 --moe-cache-fit -ctk q8_0 -ctv q8_0 --spec-type draft-mtp --spec-draft-n-max 2 --cache-ram 512 -ctxcp 2 --jinja --host 127.0.0.1 --port 18080'
ST='%USERPROFILE%\AppData\Local\Strata\install\run-qwen4-35b-a3b-ud-iq4_xs.bat'
corre(){ local n=$1 port=$2 cmd=$3
  para; sleep 6; echo "$(date +%T) == $n | antes: $(estado)"
  $S -o ExitOnForwardFailure=yes -L $port:127.0.0.1:$port $H "$cmd" </dev/null > logs/$n.log 2>&1 & local p=$!
  local t0=$SECONDS ok=
  for _ in $(seq 240); do curl -s -m 8 localhost:$port/v1/models 2>/dev/null | grep -q '"id"' && curl -s -m 60 localhost:$port/v1/chat/completions -H 'Content-Type: application/json' -d '{"model":"qwen4-35b-a3b","messages":[{"role":"user","content":"hola"}],"max_tokens":4}' | grep -q '"choices"' && { ok=1; break; }; kill -0 $p 2>/dev/null || break; sleep 3; done
  if [ -n "$ok" ]; then echo "$(date +%T) listo en $((SECONDS-t0)) s: $(estado)"
    ps1 '$x=99999;$f=(Get-Date).AddMinutes(30);while((Get-Date) -lt $f -and (Get-NetTCPConnection -State Listen -LocalPort '$port' -EA SilentlyContinue)){$a=[int]((Get-CimInstance Win32_PerfRawData_PerfOS_Memory).AvailableBytes/1MB);if($a -lt $x){$x=$a};Start-Sleep 2};"$x"' > logs/$n.ram & local r=$!
    timeout 1500 python3 -u banco2.py $n $port >> $R 2> logs/$n.err; echo "$(date +%T) banco rc=$? $(tail -1 logs/$n.err | cut -c1-200)"
    para; wait $r; echo "$n RAM libre minima: $(tail -1 logs/$n.ram) MB"
  else echo "NO CARGA $n: $(tail -5 logs/$n.log | tr '\n' ' ' | cut -c1-600)"; fi
  para; sleep 2; kill $p 2>/dev/null; wait $p 2>/dev/null; }
corre llama_1 18080 "$LL"; corre strata_1 18081 "$ST"; corre llama_2 18080 "$LL"; corre strata_2 18081 "$ST"
echo "$(date +%T) fin | $(estado)"
python3 - <<'E'
import json, statistics as s, collections
r = collections.defaultdict(list)
for l in open("ab.jsonl"):
    d = json.loads(l); r[(d["brazo"][:-2], d["tipo"])].append(d)
for t in ("codigo", "prosa", "json", "largo30k", "largo100k"):
    for b in ("llama", "strata"):
        v = r[(b, t)]
        if v: print(t, b, "tg", s.median(d["tg"] for d in v), [d["tg"] for d in v], "ttft", s.median(d["ttft_s"] for d in v), "pp", s.median(d["pp"] for d in v), "prompt", v[0]["prompt"], "n", v[0]["n"], "ok", [d.get("aguja", d["ok"]) for d in v], "razona", max(d["razona"] for d in v))
E
echo FIN
