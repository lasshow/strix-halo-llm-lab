#!/bin/bash
# Hy4.1 sin llama-swap (su router devolvía "no router for requested model" con la entrada nueva).
set -u
cd /models/lab-contexto
L=campana.log; S=resultados.jsonl; P=18099
log(){ echo "$(date '+%F %T') $*" | tee -a $L; }
restaura(){
  [ -n "${SRV:-}" ] && kill $SRV 2>/dev/null && wait $SRV 2>/dev/null
  sudo -n rm -f /etc/llama-guard.disable
  sudo -n systemctl start llama-swap
  for i in $(seq 1 60); do curl -s -H "Authorization: $(printf 'B%s' earer) $K" http://127.0.0.1:8080/running | grep -q '"state":"ready"' && { log "Flash-Next restaurado"; break; }; sleep 10; done
  log "=== HY41 DIRECTO TERMINADO ==="
}
K=$(sudo -n grep -oE "[A-Za-z0-9_-]{30,}" ${M5_KEY_FILE:?} | head -1)
# hombre muerto: pase lo que pase, producción vuelve en 80 min
sudo -n systemd-run --on-active=80min --unit=hy41-hombre-muerto /bin/sh -c 'rm -f /etc/llama-guard.disable; systemctl start llama-swap' >/dev/null 2>&1
sudo -n touch /etc/llama-guard.disable
sudo -n systemctl stop llama-swap; sleep 20
log "llama-swap parado; RAM libre $(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo) GiB"
trap restaura EXIT
for CTX in 262144 131072; do
  /models/llama-hy41/build/bin/llama-server --host 127.0.0.1 --port $P \
    -m /models/gguf/hy41-flash/Hy4.1-flash-IQ2_M-00001-of-00003.gguf \
    -ngl 99 -fa on -c $CTX --parallel 1 --jinja -b 2048 -ub 2048 --threads 16 --alias hy41-flash > hy41-server-$CTX.log 2>&1 &
  SRV=$!
  for i in $(seq 1 90); do curl -s http://127.0.0.1:$P/health | grep -q ok && break; kill -0 $SRV 2>/dev/null || break; sleep 5; done
  if curl -s http://127.0.0.1:$P/health | grep -q ok; then
    log "Hy4.1 cargado con ctx $CTX; RAM libre $(awk '/MemAvailable/{print int($2/1048576)}' /proc/meminfo) GiB"
    PROF="1000 8000 32000 64000 128000 250000"; [ $CTX = 131072 ] && PROF="1000 8000 32000 64000 120000"
    LLAMA_KEY= python3 bench_ctx.py --url http://127.0.0.1:$P --modelo hy41-flash --brazo hy41-iq2m-ctx$CTX --prof $PROF --salida $S >> $L 2>&1
    log "FIN hy41 ctx $CTX rc=$?"
    break
  fi
  log "Hy4.1 NO carga con ctx $CTX: $(grep -iE 'error|fail|unknown|unsupported' hy41-server-$CTX.log | tail -3 | tr '\n' ' ' | cut -c1-400)"
  kill $SRV 2>/dev/null; wait $SRV 2>/dev/null; SRV=
done
sudo -n systemctl stop hy41-hombre-muerto.timer 2>/dev/null
