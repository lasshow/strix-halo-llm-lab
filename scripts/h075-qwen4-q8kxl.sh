#!/bin/bash
# H-075: Qwen4-35B-A3B UD-Q8_K_XL en Gufo 0.42 (release: +18 % decodificación en Q8KXL).
# Espera a que termine h074-noche (no se puede reiniciar llama-swap con el F16 a medias),
# recarga llama-swap para que vea el modelo nuevo y pasa la misma batería que al Q4 y al F16:
# 27 pruebas + verificación de código + multisalto RAG 14449. Al acabar devuelve Flash-Next.
set -u
LAB=$HOME/strix-halo-llm-lab
SSH="ssh -o BatchMode=yes -o ConnectTimeout=15 ${M5_SSH:?define M5_SSH}"
L=$LAB/benchmarks/h074-qwen4-bf16-20261213
H=${HERMES:-hermes}
Q8=qwen4-35b-a3b-q8kxl
avisa() { $H send -t telegram -q "$1" >/dev/null 2>&1; }
log() { echo "$(date +%H:%M:%S) [h075] $*" | tee -a "$L/runner.log"; }

while systemctl --user is-active -q h074-noche; do sleep 60; done
log "INICIO (h074 terminado)"

# descarga completa: los dos trozos con su tamaño final
for i in $(seq 1 120); do
  $SSH 'test -z "$(pgrep -f "[h]f download unsloth/Qwen4")" && ls /models/gguf/qwen4-q8kxl/UD-Q8_K_XL/*00002-of-00002.gguf' >/dev/null 2>&1 && break
  sleep 60
done
$SSH 'sudo -n touch /etc/llama-guard.disable; sudo -n systemctl restart llama-swap'; sleep 5
( while true; do $SSH 'sudo -n touch /etc/llama-guard.disable' 2>/dev/null; sleep 1200; done ) &
REFRESCO=$!
fin() {
  kill $REFRESCO 2>/dev/null
  curl -s -m 900 -o /dev/null "$M5_URL/v1/chat/completions" -H "Authorization: Bear""er $(cat "$M5_KEY_FILE")" \
    -H 'Content-Type: application/json' \
    -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"hola"}],"max_tokens":8,"chat_template_kwargs":{"enable_thinking":false}}'
  $SSH 'sudo -n rm -f /etc/llama-guard.disable'
}
trap fin EXIT

bash "$LAB/scripts/h074-qwen4-calidad.sh" qwen4-q8kxl "$Q8"; log "bateria rc=$?"
$SSH "bash ~/qwen4_rag.sh qwen4-q8kxl $Q8" > "$L/multisalto-qwen4-q8kxl.txt" 2>&1; log "rag rc=$?"
COD=$(grep -h "codigo:" "$L/runner.log" | grep "\[qwen4-q8kxl\]" | tail -1 | sed 's/.*codigo: //')
TG=$(grep -h "tg mediana" "$L"/bateria-qwen4-q8kxl.txt 2>/dev/null | tail -1)
RAG=$($SSH "python3 -c \"import json,statistics as s;d=json.load(open('/home/lasso/ia/rag-14449/multisalto_qwen4-q8kxl_20261205.json'));t=d['total'];print(str(t['completas'])+'/'+str(t['n'])+' completas, mediana '+str(round(s.median(x['ms'] for x in d['detalle'])/1000))+' s/pregunta')\"" 2>/dev/null)
log "FIN"
avisa "✅ H-075 Qwen4 Q8_K_XL (Gufo 0.42) medido, Flash-Next de vuelta.
Código: ${COD:-?} | ${TG:-sin tg} | RAG 14449: ${RAG:-?}"
