#!/bin/bash
# Ventana A/B Qwen4: MTP viejo vs MTP nuevo vs DFlash2 (Gufo 0.41.0). Restaura produccion al salir.
set -u
D=/models/gguf/qwen4-041
VOL=/models/containers/storage/volumes/gufo-models/_data
IMG=ghcr.io/gufo-org/toolboxes/gufo-runtime@sha256:d7dd91fb093320dd655deaf8bf8a6c58ae38e383aaf5272c774ccf6a6a0a15c3
OUT=$D/resultados-$(date +%Y%m%d-%H%M).jsonl
LOG=$D/ventana.log
exec >>"$LOG" 2>&1
echo "=== INICIO $(date)"

restaurar() {
  echo "--- restaurar $(date)"
  podman rm -f gufo-q4test >/dev/null 2>&1
  sudo rm -f /etc/llama-guard.disable
  sudo rm -f /run/llama-guard.swap-pause
  sudo systemctl start llama-swap
  KEY=$(grep -oP '(?<=^M5_KEY_QWEN=).*' /etc/llama-server/llama-swap.env | tr -d '"' | head -1)
  for i in $(seq 1 40); do
    c=$(curl -s -o /dev/null -w '%{http_code}' -m 120 -H "Authorization: Bearer $KEY" -H 'Content-Type: application/json' \
      -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"hola"}],"max_tokens":8}' http://127.0.0.1:8080/v1/chat/completions)
    echo "carga flash-next intento $i -> $c"
    [ "$c" = "200" ] && break
    sleep 10
  done
  echo "=== FIN $(date)"
}
trap restaurar EXIT
trap "exit 1" TERM INT

# 1) descarga terminada y verificada contra models.lock de v0.41.0
for i in $(seq 1 120); do grep -q '^FIN' $D/bajar.log && break; sleep 15; done
grep -q 'df7f699db92f4950ec820c89925eb40d912ea6a4c3f0388610b37ffe8a9421e6' $D/sha.txt || { echo "SHA shard1 NO coincide"; exit 1; }
grep -q 'a03cca1d7211e663fd032689fe8c128c7d7e8cb47f19632747875fa75cee0cac' $D/sha.txt || { echo "SHA dflash2 NO coincide"; exit 1; }
[ -e $D/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf ] || sudo ln $VOL/qwen4-35b-a3b-q4/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00002-of-00002.gguf $D/UD-Q4_K_XL/
echo "verificado"; cat $D/sha.txt

# 2) parar todo lo grande via llama-swap y bloquear rearranques
sudo touch /etc/llama-guard.disable
sudo touch /run/llama-guard.swap-pause
sudo systemctl stop llama-swap
sudo systemctl stop llama-flashnext llama-uncensored llama-ds41 llama-qwen4
for c in gufo-flashnext gufo-uncensored gufo-ds41 gufo-qwen4; do podman rm -f $c >/dev/null 2>&1; done
pkill -f m5-gemma-run 2>/dev/null; sleep 10; sudo touch /etc/llama-guard.disable
free -g | head -2

brazo() {  # nombre modelo spec extra
  local n=$1 m=$2 s=$3; shift 3
  podman rm -f gufo-q4test >/dev/null 2>&1
  podman run -d --name gufo-q4test --device /dev/kfd --device /dev/dri --group-add keep-groups \
    --ulimit memlock=-1 --security-opt label=disable -v "$VOL":/models:ro -v $D:/nuevo:ro \
    -p 127.0.0.1:18091:8080 "$IMG" gufo serve --host 0.0.0.0 --port 8080 --sessions 2 llm \
    -m "$m" --speculative "$s" "$@" --context 1048576 --served-model-name qwen4-35b-a3b >/dev/null
  for i in $(seq 1 120); do
    [ "$(curl -s -o /dev/null -w '%{http_code}' -m 5 http://127.0.0.1:18091/health)" = 200 ] && break
    sleep 5
  done
  echo "--- brazo $n health=$(curl -s -o /dev/null -w '%{http_code}' -m 5 http://127.0.0.1:18091/health) $(date)"; free -g | sed -n 2p
  podman logs gufo-q4test 2>&1 | tail -8
  [ "$(curl -s -o /dev/null -w '%{http_code}' -m 5 http://127.0.0.1:18091/health)" = 200 ] || { echo "brazo $n NO arranca"; podman rm -f gufo-q4test >/dev/null 2>&1; return; }
  python3 -u $D/bench_dflash2.py "$n" "$OUT" || echo "bench $n fallo"
  podman logs gufo-q4test 2>&1 | grep -iE "dflash|mtp|draft|accept" | tail -5
  podman rm -f gufo-q4test >/dev/null 2>&1
}

brazo mtp_viejo /models/qwen4-35b-a3b-q4/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf mtp
brazo mtp_nuevo /nuevo/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf mtp
brazo dflash2 /nuevo/UD-Q4_K_XL/Qwen4-35B-A3B-UD-Q4_K_XL-00001-of-00002.gguf dflash2 --dflash-model /nuevo/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf
echo "RESULTADOS en $OUT"
