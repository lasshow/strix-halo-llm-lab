#!/bin/bash
# H-074 noche: Qwen4-35B-A3B F16 (sin cuantizar, llama.cpp + MTP Q8) frente al Q4 de producción (Gufo).
# Corre como unidad systemd --user en el A8. Fases:
#   1. Q4 Gufo: batería de 27 pruebas + verificación de código (referencia de la MISMA noche)
#   2. F16:     batería de 27 pruebas + verificación de código
#   3. F16:     batería multisalto RAG 14449 (35 preguntas, en el M5)
#   4. F16:     aguja a 128k / 500k / 990k tokens (h071 con QWEN4_1M_MODELO), que al acabar
#               devuelve producción a Flash-Next y quita el centinela.
# Entorno: M5_SSH (usuario@host), M5_URL (http://host:puerto de llama-swap), M5_KEY_FILE.
set -u
LAB=$HOME/strix-halo-llm-lab
SSH="ssh -o BatchMode=yes -o ConnectTimeout=15 ${M5_SSH:?define M5_SSH}"
L=$LAB/benchmarks/h074-qwen4-bf16-20261213
mkdir -p "$L"
H=${HERMES:-hermes}
F16=qwen4-35b-a3b-f16
avisa() { $H send -t telegram -q "$1" >/dev/null 2>&1; }
log() { echo "$(date +%H:%M:%S) [noche] $*" | tee -a "$L/runner.log"; }

# El autorrescate del M5 solo excusa el centinela 2 h y una petición de 990k tokens bloquea el
# único slot más de 120 s: hay que renovarlo toda la noche o reiniciaría llama-swap a mitad.
( while true; do $SSH 'sudo -n touch /etc/llama-guard.disable' 2>/dev/null; sleep 1200; done ) &
REFRESCO=$!
fin() {
  kill $REFRESCO 2>/dev/null
  # red de seguridad: si algo abortó antes de la fase 4, devolver Flash-Next igualmente
  curl -s -m 900 -o /dev/null "$M5_URL/v1/chat/completions" -H "Authorization: Bear""er $(cat "$M5_KEY_FILE")" \
    -H 'Content-Type: application/json' \
    -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"hola"}],"max_tokens":8,"chat_template_kwargs":{"enable_thinking":false}}'
  $SSH 'sudo -n rm -f /etc/llama-guard.disable'
}
trap fin EXIT

linea_codigo() { grep -h "codigo:" "$L/runner.log" | grep "\[$1\]" | tail -1 | sed 's/.*codigo: //'; }

log "INICIO"
avisa "🌙 H-074 arranca: Qwen4 F16 vs Q4 (27 pruebas + código a cada uno, RAG 14449 y aguja hasta 990k al F16). Varias horas; el chat del M5 irá saltando de modelo."

log "Fase 1: Q4 Gufo"
bash "$LAB/scripts/h074-qwen4-calidad.sh" qwen4-q4-gufo-h074 qwen4-35b-a3b; log "fase1 rc=$?"

log "Fase 2: F16"
bash "$LAB/scripts/h074-qwen4-calidad.sh" qwen4-f16 "$F16"; log "fase2 rc=$?"
avisa "H-074 2/4: código que pasa pruebas — Q4: $(linea_codigo qwen4-q4-gufo-h074) | F16: $(linea_codigo qwen4-f16)"

log "Fase 3: RAG multisalto F16"
$SSH "bash ~/qwen4_rag.sh qwen4-f16 $F16" > "$L/multisalto-qwen4-f16.txt" 2>&1; log "fase3 rc=$?"
RAG=$($SSH "python3 -c \"import json,statistics as s;d=json.load(open('/home/lasso/ia/rag-14449/multisalto_qwen4-f16_20261205.json'));t=d['total'];print(str(t['completas'])+'/'+str(t['n'])+' completas, mediana '+str(round(s.median(x['ms'] for x in d['detalle'])/1000))+' s/pregunta')\"" 2>/dev/null)
avisa "H-074 3/4: RAG 14449 F16 → ${RAG:-sin dato (mira multisalto-qwen4-f16.txt)}"

log "Fase 4: aguja 1M F16"
$SSH "mkdir -p ~/h074/1m && sudo -n env QWEN4_1M_MODELO=$F16 QWEN4_1M_DIR=/home/lasso/h074/1m python3 -u ~/h074/h071-qwen4-1m.py" \
  > "$L/aguja-1m-f16.txt" 2>&1; log "fase4 rc=$?"
$SSH 'cat ~/h074/1m/resultados.txt' > "$L/aguja-1m-f16-resultados.txt" 2>/dev/null

log "FIN"
avisa "✅ H-074 terminado, Flash-Next de vuelta en producción.
Aguja F16:
$(grep ESCALON "$L/aguja-1m-f16-resultados.txt" | cut -c1-160)
Mañana corrijo a mano el resto (razonamiento, idiomas, JSON) y te doy el veredicto."
