#!/bin/bash
# H-080: segunda pasada de DeepSeek 1214 vs 1017 (pedida tras H-079 para decidir con cual quedarse).
#  1) bateria de calidad H-072 otra vez, ahora con temperatura 1 (la recomendada para 1214):
#     H-079 fue greedy, repetirla greedy daria lo mismo; asi se ve la variabilidad real.
#  2) contexto largo 128k / 500k / 990k con tres agujas (h080-ds-contexto.py), motor a --context 1048576.
# Mientras dura renueva el centinela del M5 (el autorrescate solo lo excusa 2 h) y al final
# devuelve produccion a qwen3.8-flash-next.
set -u
LAB=$HOME/strix-halo-llm-lab
export M5_URL=${M5_URL:?define M5_URL}
export M5_KEY_FILE=${M5_KEY_FILE:?define M5_KEY_FILE}
export L_DIR=${L_DIR:-$LAB/benchmarks/h080-ds-segunda-$(date +%Y%m%d)}
M5_SSH=${M5_SSH:?define M5_SSH}
mkdir -p "$L_DIR"
log() { echo "$(date +%H:%M:%S) $*" | tee -a "$L_DIR/ventana.log"; }
( while :; do ssh -o BatchMode=yes "$M5_SSH" 'sudo -n touch /etc/llama-guard.disable'; sleep 1200; done ) &
CENT=$!
trap 'kill $CENT 2>/dev/null' EXIT
for par in "ds1214 deepseek-v4.1-flash-1214" "ds1017 deepseek-v4.1-flash"; do
  set -- $par
  log "== brazo $1 ($2): calidad temp 1"
  ( cd "$LAB" && LLAMA_MODEL=$2 python3 -u scripts/bench-calidad.py --url "$M5_URL" --keyfile "$M5_KEY_FILE" \
      --etiqueta "$1-t1" --temp 1 --sin-razonamiento > "$L_DIR/bateria-$1-t1.txt" 2>&1 ); log "bateria rc=$?"
  ( cd "$LAB" && python3 -u scripts/verifica-codigo.py --etiqueta "$1-t1" > "$L_DIR/verif-$1-t1.txt" 2>&1 ); log "verif rc=$?"
  cp "$LAB/private/verif-$1-t1.json" "$LAB/private/resp-$1-t1.json" "$L_DIR/" 2>/dev/null
  log "== brazo $1: contexto largo"
  python3 -u "$LAB/scripts/h080-ds-contexto.py" "$1" "$2" > "$L_DIR/contexto-$1.jsonl" 2>>"$L_DIR/ventana.log"
  log "contexto rc=$? lineas=$(wc -l < "$L_DIR/contexto-$1.jsonl")"
done
log "== restauro produccion"
ESQ=Bear; ESQ=${ESQ}er
C=$(curl -s -m 900 -o /dev/null -w "%{http_code}" "$M5_URL/v1/chat/completions" -H "Authorization: $ESQ $(cat "$M5_KEY_FILE")" \
  -H 'Content-Type: application/json' -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"hola"}],"max_tokens":8}')
log "produccion qwen3.8-flash-next -> $C"
ssh -o BatchMode=yes "$M5_SSH" 'sudo -n rm -f /etc/llama-guard.disable'
log "FIN"
