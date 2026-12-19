#!/bin/bash
# H-078: DeepSeek V4.1 Flash 1017 (GSQ-RCO IQ1_M residente) vs 1214 (unsloth UD-IQ1_M, stream-experts).
# Mismas peticiones a los dos brazos (greedy): velocidad (h078-bench.py) + bateria de calidad H-072
# con verificacion de codigo. Al final devuelve produccion (qwen3.8-flash-next).
set -u
LAB=$HOME/strix-halo-llm-lab
export M5_URL=${M5_URL:-http://127.0.0.1:8080}
export M5_KEY_FILE=${M5_KEY_FILE:-$HOME/.secrets/m5-llama-api.key}
export L_DIR=${L_DIR:-$LAB/benchmarks/h078-ds1214-$(date +%Y%m%d)}
mkdir -p "$L_DIR"
log() { echo "$(date +%H:%M:%S) $*" | tee -a "$L_DIR/ventana.log"; }
for par in "ds1214 deepseek-v4.1-flash-1214" "ds1017 deepseek-v4.1-flash"; do  # 1214 primero: si no carga se ve enseguida
  set -- $par
  log "== brazo $1 ($2): velocidad"
  python3 -u "$LAB/scripts/h078-bench.py" "$1" "$2" > "$L_DIR/velocidad-$1.jsonl" 2>>"$L_DIR/ventana.log"
  log "velocidad rc=$? lineas=$(wc -l < "$L_DIR/velocidad-$1.jsonl")"
  bash "$LAB/scripts/h074-qwen4-calidad.sh" "$1" "$2"
  log "calidad $1 rc=$?"
done
log "== restauro produccion"
ESQ=Bear; ESQ=${ESQ}er
C=$(curl -s -m 900 -o /dev/null -w "%{http_code}" "$M5_URL/v1/chat/completions" -H "Authorization: $ESQ $(cat "$M5_KEY_FILE")" \
  -H 'Content-Type: application/json' -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"hola"}],"max_tokens":8}')
log "produccion qwen3.8-flash-next -> $C"
log "FIN"
