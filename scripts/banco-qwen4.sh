#!/bin/bash
# Banco de pruebas Qwen4: descarga el GGUF, lo sirve en loopback con llama.cpp y
# lo compara con Flash-Next (produccion en :18080) en velocidad y calidad.
#
# PREREQUISITO (una vez, cuando salgan los pesos): la build de llama.cpp del M5
# tiene que incluir el soporte qwen4 (PR ggml-org/llama.cpp#33626, fusionado
# 3-dic-2026). Sin eso, llama-server aborta con "unknown architecture qwen4".
# Compilar igual que la build productiva (ver skill strix-halo-llm-ops) y apuntar
# LLAMA_BIN al binario nuevo.
#
# Uso (en el M5):
#   bash banco-qwen4.sh <repo_hf> <fichero.gguf> <model_id> [ctx]
#   bash banco-qwen4.sh Qwen/Qwen4-35B-A3B-GGUF Qwen4-35B-A3B-Q4_K_M.gguf qwen4-35b-a3b 131072
set -euo pipefail

REPO=${1:?repo HF (sin https)}
FICHERO=${2:?nombre del GGUF}
MODELO_ID=${3:?model id para las peticiones}
CTX=${4:-131072}
PUERTO=18090
URL_NUEVO="http://127.0.0.1:$PUERTO"
URL_PROD="http://127.0.0.1:18080"
DIR_GGUF="/models/gguf/qwen4"
DIR_OUT="${STRIX_OUT:-/home/lasso/qwen4-banco}"
LLAMA_BIN=${LLAMA_BIN:-/models/llama-current/build/bin/llama-server}
HERE="$(cd "$(dirname "$0")" && pwd)"

mkdir -p "$DIR_GGUF" "$DIR_OUT"
echo "== 1/4 descargando $REPO/$FICHERO =="
if [ ! -s "$DIR_GGUF/$FICHERO" ]; then
  curl -fL --retry 3 -o "$DIR_GGUF/$FICHERO" \
    "https://huggingface.co/$REPO/resolve/main/$FICHERO"
fi

echo "== 2/4 arrancando $MODELO_ID en :$PUERTO =="
nohup "$LLAMA_BIN" -m "$DIR_GGUF/$FICHERO" --host 127.0.0.1 --port "$PUERTO" \
  -c "$CTX" --jinja > "$DIR_OUT/llama-qwen4.log" 2>&1 &
SRV_PID=$!
trap 'kill $SRV_PID 2>/dev/null || true' EXIT
for i in $(seq 1 180); do
  sleep 2
  curl -sf -o /dev/null "$URL_NUEVO/health" && break
done
curl -sf -o /dev/null "$URL_NUEVO/health" || { echo "no arranca $MODELO_ID"; tail -20 "$DIR_OUT/llama-qwen4.log"; exit 1; }

echo "== 3/4 calidad vs Flash-Next =="
python3 "$HERE/bench-calidad-motores.py" --base "$URL_PROD" --model qwen3.8-flash-next \
  --etiqueta flasnext-prod --salida "$DIR_OUT/calidad-prod.jsonl" || true
python3 "$HERE/bench-calidad-motores.py" --base "$URL_NUEVO" --model "$MODELO_ID" \
  --etiqueta qwen4 --salida "$DIR_OUT/calidad-qwen4.jsonl" || true

echo "== 4/4 barrido de contexto =="
LLAMA_API_KEY=x python3 "$HERE/bench-context.py" --url "$URL_NUEVO" \
  --tokens 4000 16000 32000 65000 100000 --passes 2 || true

echo "listo. Resultados en $DIR_OUT/"
