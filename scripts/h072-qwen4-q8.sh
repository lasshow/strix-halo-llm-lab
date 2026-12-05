#!/bin/bash
# Fase Q8 (llama.cpp) de la prueba de calidad Qwen4. Corre con sudo en el M5.
#   qwen4_q8.sh start | stop
set -u
D=/models/gguf/qwen4-35b-a3b
case "$1" in
start)
  touch /etc/llama-guard.disable
  systemctl stop llama-swap
  for m in qwen4 qwen; do sudo -u "${M5_USER:?}" XDG_RUNTIME_DIR=/run/user/1000 /usr/local/bin/m5-swap-stop $m >/dev/null 2>&1; done
  systemctl stop llama-flashnext llama-qwen4 llama-uncensored 2>/dev/null
  sleep 5
  systemd-run --unit=qwen4-q8 --uid="${M5_USER:?}" --property=RuntimeMaxSec=7200 \
    /models/llama-qwen4/build/bin/llama-server -m $D/Qwen4-35B-A3B-Q8_0.gguf -ngl 99 -c 65536 \
    -fa on -np 1 --jinja --host 127.0.0.1 --port 18096 --no-webui
  for i in $(seq 120); do curl -sf -m3 127.0.0.1:18096/health >/dev/null && { echo "Q8 listo en $((i*3)) s"; exit 0; }; sleep 3; done
  echo "Q8 NO arranca"; journalctl -u qwen4-q8 --no-pager | tail -5; exit 1 ;;
stop)
  systemctl stop qwen4-q8 2>/dev/null
  sleep 3
  systemctl start llama-swap
  sleep 5
  echo "llama-swap: $(systemctl is-active llama-swap)" ;;
esac
