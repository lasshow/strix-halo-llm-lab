#!/bin/bash
# H-074: batería de calidad de H-072 (27 pruebas + verificación de código) contra UN modelo
# servido por llama-swap. Se lanza una vez por brazo (Q4 de referencia y BF16) la misma noche.
#   h074-qwen4-calidad.sh <etiqueta> <modelo-llama-swap>
# Entorno: M5_URL (http://host:puerto de llama-swap) y M5_KEY_FILE (fichero con la clave).
set -u
E=${1:?etiqueta}; MOD=${2:?modelo}
LAB=$HOME/strix-halo-llm-lab
URL=${M5_URL:?define M5_URL}
KEYF=${M5_KEY_FILE:?define M5_KEY_FILE}
L=${L_DIR:-$LAB/benchmarks/h074-qwen4-bf16-20261213}
mkdir -p "$L"
ESQ=Bear; ESQ=${ESQ}er
log() { echo "$(date +%H:%M:%S) [$E] $*" | tee -a "$L/runner.log"; }
carga() {  # fuerza a llama-swap a cargar el modelo y devuelve el código HTTP
  curl -s -m 1500 -o /dev/null -w "%{http_code}" "$URL/v1/chat/completions" \
    -H "Authorization: $ESQ $(cat "$KEYF")" -H 'Content-Type: application/json' \
    -d "{\"model\":\"$MOD\",\"messages\":[{\"role\":\"user\",\"content\":\"hola\"}],\"max_tokens\":8,\"chat_template_kwargs\":{\"enable_thinking\":false}}"
}

log "INICIO modelo=$MOD"
C=$(carga); log "carga -> $C"
[ "$C" = 200 ] || { log "ABORTO: el modelo no carga"; exit 1; }
( cd "$LAB" && LLAMA_MODEL=$MOD python3 -u scripts/bench-calidad.py --url "$URL" --keyfile "$KEYF" \
    --etiqueta "$E" --sin-razonamiento > "$L/bateria-$E.txt" 2>&1 ); log "bateria rc=$?"
( cd "$LAB" && python3 -u scripts/verifica-codigo.py --etiqueta "$E" > "$L/verif-$E.txt" 2>&1 ); log "verif rc=$?"
cp "$LAB/private/verif-$E.json" "$L/" 2>/dev/null
log "codigo: pasan $(grep -oP 'PASA LAS PRUEBAS\s+\K[0-9]+' "$L/verif-$E.txt"), compilan sin pruebas $(grep -oP 'COMPILA \(sin pruebas\)\s+\K[0-9]+' "$L/verif-$E.txt"), fallan $(grep -oP 'COMPILA PERO FALLA\s+\K[0-9]+' "$L/verif-$E.txt"), no compilan $(grep -oP 'NO COMPILA\s+\K[0-9]+' "$L/verif-$E.txt")"
log "FIN"
