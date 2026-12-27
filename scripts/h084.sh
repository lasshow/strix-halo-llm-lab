#!/bin/bash
# H-084: llama.cpp oficial v1.2.0 frente a la build de producción 81ef10ea+parche (28-sep) en los
# modelos que lanza llama-swap con /models/llama-current: Gemma 4 26B-A4B (MTP+visión), Qwen3-8B,
# Jev 2B y embeddings. DeepSeek y Qwen4/Flash-Next van con Gufo: no les afecta.
# Compila en directorio propio (builds.sh), mide con ventana (llama-swap parado + hombre muerto)
# y promueve solo si no empeora (>=97 % en pp y tg) y pasan los smokes. Vuelta atrás: builds.sh volver.
set -u
cd /models/lab-contexto
L=h084.log; R=${R:-h084.jsonl}; P=18199
log(){ echo "$(date '+%F %T') $*" | tee -a $L; }
SHA=7b923e60af99239b876f33c192b736623ab573cf   # tag v1.2.0
VIEJA=/models/llama-builds/81ef10ea58fcc8a591cec50dc4b45e0bb00d9022+7fc180de
NUEVA=/models/llama-builds/$SHA
G=/models/gguf/gemma4-26b-a4b

log "=== H-084 compilar v1.2.0 (R=$R) ==="
if [ ! -x $NUEVA/build/bin/llama-server ]; then
  bash /models/lab-contexto/builds.sh construir /models/llama.cpp $SHA >> $L 2>&1 || { log "COMPILACION FALLA"; exit 1; }
fi
sudo -n semanage fcontext -a -t bin_t "/models/llama-builds/[^/]+/build/bin(/.*)?" 2>/dev/null
sudo -n restorecon -RF $NUEVA/build/bin
$NUEVA/build/bin/llama-server --version 2>&1 | tail -1 | tee -a $L

restaura(){
  [ -n "${SRV:-}" ] && kill $SRV 2>/dev/null && wait $SRV 2>/dev/null
  sudo -n rm -f /etc/llama-guard.disable
  sudo -n systemctl start llama-swap
  sudo -n systemctl stop h084-hombre-muerto.timer 2>/dev/null
  log "llama-swap $(systemctl is-active llama-swap)"
}
sudo -n systemd-run --on-active=75min --unit=h084-hombre-muerto /bin/sh -c 'rm -f /etc/llama-guard.disable; systemctl start llama-swap' >/dev/null 2>&1
sudo -n touch /etc/llama-guard.disable
sudo -n systemctl stop llama-swap; sleep 15
trap restaura EXIT
log "ventana abierta; RAM libre $(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo) GiB"

mide(){ # build etiqueta-modelo args...
  local b=$1 m=$2; shift 2
  $b/build/bin/llama-server --port $P --host 127.0.0.1 "$@" > srv-$m-$(basename $b | cut -c1-8).log 2>&1 &
  SRV=$!
  for i in $(seq 1 120); do curl -s http://127.0.0.1:$P/health | grep -q ok && break; kill -0 $SRV 2>/dev/null || break; sleep 2; done
  if ! curl -s http://127.0.0.1:$P/health | grep -q ok; then
    log "NO ARRANCA $m en $(basename $b)"; echo "{\"build\":\"$(basename $b)\",\"modelo\":\"$m\",\"error\":\"no arranca\"}" >> $R
    kill $SRV 2>/dev/null; wait $SRV 2>/dev/null; SRV=; return
  fi
  python3 h084-mide.py --url http://127.0.0.1:$P --build "$(basename $b)" --modelo $m >> $R 2>>$L
  kill $SRV; wait $SRV 2>/dev/null; SRV=
}
for b in $VIEJA $NUEVA; do
  mide $b gemma4 -m $G/gemma-4-26B-A4B-it-Q8_0.gguf --mmproj $G/mmproj-F16.gguf \
    -md $G/mtp-gemma-4-26B-A4B-it.gguf --spec-type draft-mtp --spec-draft-n-max 4 \
    -ngl 99 -ngld 99 -fa on -c 131072 -np 1 --jinja
  mide $b qwen3-8b -m /models/gguf/qwen3-8b-q4km.gguf -ngl 99 -c 16384 -fa on
  mide $b jev-2b -m /models/gguf/jev-style-2b/Jev-Style-Qwen3.5-2B-Decision-Q8_0.gguf -ngl 99 -c 8192 -fa on
  mide $b embeddings -m /models/gguf/qwen3-embedding-0.6b/Qwen3-Embedding-0.6B-Q8_0.gguf --embedding -ngl 99 -c 8192
done
log "medidas hechas"
python3 h084-decide.py $R $(basename $VIEJA) $SHA | tee -a $L
if tail -1 $L | grep -q "^PROMOVER"; then
  bash /models/lab-contexto/builds.sh promover $SHA >> $L 2>&1 && log "PROMOVIDA v1.2.0 -> $(readlink /models/llama-current)"
else
  log "NO se promueve: producción sigue en $(readlink /models/llama-current)"
fi
log "=== H-084 TERMINADO ==="
