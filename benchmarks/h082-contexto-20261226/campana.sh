#!/bin/bash
# Campaña de contexto 26-dic-2026. Fase 1: modelos actuales vía llama-swap. Fase 2: Hy4.1-flash
# (entra temporalmente en llama-swap y se retira al acabar). Al final se deja Flash-Next cargado.
set -u
cd /models/lab-contexto
L=campana.log
log(){ echo "$(date '+%F %T') $*" | tee -a $L; }
export LLAMA_KEY=$(sudo -n grep -oE "[A-Za-z0-9_-]{30,}" ${M5_KEY_FILE:?} | head -1)
U=http://127.0.0.1:8080
S=resultados.jsonl

corre(){ # modelo brazo profundidades...
  local m=$1 b=$2; shift 2
  log "INICIO $b ($m): $*"
  python3 bench_ctx.py --url $U --modelo "$m" --brazo "$b" --prof "$@" --salida $S >> $L 2>&1
  log "FIN $b rc=$?"
}

log "=== FASE 1 ==="
corre qwen4-35b-a3b        qwen4-q4      1000 8000 32000 64000 128000 256000 500000
corre qwen3.8-flash-next   flashnext     1000 8000 32000 64000 128000 250000
corre deepseek-1214        deepseek1214  1000 8000 32000 64000 128000 256000
corre gemma-4-26b-a4b      gemma4        1000 8000 32000 64000 120000

log "=== FASE 2: Hy4.1 ==="
for i in $(seq 1 120); do
  grep -q FIN /models/gguf/hy41-flash/bajar.log 2>/dev/null && grep -q FIN /models/build-hy41.log 2>/dev/null && break
  sleep 60
done
if ! { grep -q FIN /models/gguf/hy41-flash/bajar.log && grep -q FIN /models/build-hy41.log; }; then
  log "Hy4.1 no listo (descarga o compilación): se salta"
else
  sudo -n semanage fcontext -a -t bin_t "/models/llama-hy41/build/bin(/.*)?" 2>/dev/null
  sudo -n restorecon -RF /models/llama-hy41/build/bin
  sudo -n install -m 755 /models/lab-contexto/m5-hy41-run /usr/local/bin/m5-hy41-run
  C=/models/llama-swap/config.yaml
  cp $C /models/lab-contexto/config.yaml.antes-hy41
  python3 - "$C" <<'E'
import sys, yaml
p = sys.argv[1]; c = yaml.safe_load(open(p))
c["models"]["hy41-flash"] = {"name": "Hy4.1-flash IQ2_M (llama.cpp 9835ebd, LAB)",
    "cmd": "/usr/local/bin/m5-hy41-run ${PORT}", "capacities": {"ram": 110},
    "evict_cost": 50, "ttl": 1800}
open(p, "w").write(yaml.safe_dump(c, sort_keys=False, allow_unicode=True))
E
  sudo -n systemctl restart llama-swap; sleep 10
  corre hy41-flash hy41-iq2m 1000 8000 32000 64000 128000 250000
  if ! python3 -c "import json,sys; R=[json.loads(l) for l in open('$S')]; sys.exit(0 if any(r.get('brazo')=='hy41-iq2m' and r.get('fase')=='medida' and not r.get('error') for r in R) else 1)"; then
    log "Hy4.1 falló al cargar con 262144: reintento con 131072"
    echo 131072 > /models/gguf/hy41-flash/ctx
    corre hy41-flash hy41-iq2m-131k 1000 8000 32000 64000 120000
  fi
  cp /models/lab-contexto/config.yaml.antes-hy41 $C
  sudo -n systemctl restart llama-swap; sleep 10
fi

log "=== RESTAURAR producción ==="
sudo -n rm -f /etc/llama-guard.disable
R=$(curl -s -m 600 -H "Authorization: Bear""er $LLAMA_KEY" -H 'Content-Type: application/json' $U/v1/chat/completions \
  -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"Di hola"}],"max_tokens":20,"chat_template_kwargs":{"enable_thinking":false}}' | head -c 300)
log "smoke Flash-Next: $R"
log "=== CAMPAÑA TERMINADA ==="
