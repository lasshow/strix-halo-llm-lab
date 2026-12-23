#!/bin/bash
# H-081 ventana: Gufo (produccion) vs Crucible v0.56.0 (Qwen4 EXL3 4.08 HQ y NemoChonk Nano) en el M5.
# Se lanza como root con systemd-run; el deadman (crucible-deadman.timer) llama a m5-crucible-restore.
set -u
D=/models/crucible; R=$D/h081; mkdir -p $R; chown lasso:lasso $R
LOG=$R/ventana.log; exec >>"$LOG" 2>&1
B="python3 -u $D/h081-bench.py"
IMG=ghcr.io/jaedync/crucible-strix-halo:v0.56.0
L="sudo -u lasso XDG_RUNTIME_DIR=/run/user/1000"
log() { echo "$(date '+%F %T') $*"; }
trap '/usr/local/bin/m5-crucible-restore; log FIN-restaurado' EXIT

log "espera descarga NemoChonk"
for i in $(seq 1 120); do grep -q NEMO_OK $D/descarga.log && break; sleep 30; done
grep -q NEMO_OK $D/descarga.log || { log "NemoChonk sin bajar: solo Qwen4"; }

# ---- 1) Gufo en produccion (mismas condiciones que el dia a dia) ----
SW=http://127.0.0.1:8080
for m in qwen3.8-flash-next qwen4-35b-a3b; do
  log "gufo $m velocidad"; $B velocidad --url $SW --modelo $m --brazo gufo-$m --keyfile $D/swapkey >> $R/velocidad.jsonl
  log "gufo $m concurrencia"; $B concurrencia --url $SW --modelo $m --brazo gufo-$m --keyfile $D/swapkey >> $R/concurrencia.jsonl
done

# ---- 2) parar produccion ----
log "parando produccion"
touch /etc/llama-guard.disable /run/llama-guard.swap-pause
systemctl stop llama-swap; systemctl stop llama-flashnext llama-qwen4 2>/dev/null
sleep 10; free -g | head -2

brazo() {  # brazo <etiqueta> <dir-modelo> [args extra]
  local et=$1 dir=$2; shift 2
  touch /etc/llama-guard.disable
  $L podman rm -f crucible-h081 >/dev/null 2>&1
  log "crucible $et arrancando"
  $L podman run -d --name crucible-h081 --device /dev/kfd --device /dev/dri --group-add keep-groups \
     --ipc=host --ulimit memlock=-1:-1 --security-opt seccomp=unconfined --network=host \
     -v "$dir":/models:ro $IMG /models --host 127.0.0.1 --port 18300 --ctx 65536 --streams 4 "$@"
  local ok=0
  for i in $(seq 1 120); do
    curl -sf -m 5 127.0.0.1:18300/v1/models >/dev/null && { ok=1; break; }
    $L podman ps -q -f name=crucible-h081 | grep -q . || break
    sleep 10
  done
  $L podman logs --tail 60 crucible-h081 > $R/arranque-$et.log 2>&1
  [ $ok = 1 ] || { log "crucible $et NO arranco (ver arranque-$et.log)"; return 1; }
  local mid; mid=$(curl -s 127.0.0.1:18300/v1/models | python3 -c 'import json,sys;print(json.load(sys.stdin)["data"][0]["id"])')
  log "crucible $et listo como $mid ($(free -g | awk '/Mem/{print $3"G usados"}'))"
  $B velocidad --url http://127.0.0.1:18300 --modelo "$mid" --brazo crucible-$et >> $R/velocidad.jsonl
  $B concurrencia --url http://127.0.0.1:18300 --modelo "$mid" --brazo crucible-$et >> $R/concurrencia.jsonl
  touch /etc/llama-guard.disable
  log "crucible $et RAG 14449"
  $L env BACKEND=http://127.0.0.1:18300 bash /home/lasso/qwen4_rag.sh crucible-$et "$mid" > $R/rag-$et.log 2>&1
  tail -5 $R/rag-$et.log
  $L podman logs --tail 40 crucible-h081 > $R/final-$et.log 2>&1
  $L podman rm -f crucible-h081 >/dev/null 2>&1
}

brazo qwen4 $D/qwen4-exl3-4.08hq
grep -q NEMO_OK $D/descarga.log && brazo nemochonk $D/nemochonk-nano --no-vision
log "ventana completa"
