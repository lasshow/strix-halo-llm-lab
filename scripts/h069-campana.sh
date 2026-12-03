#!/bin/bash
# H-069: A/B de la cache de contexto de Gufo (RAM 4/8 GiB, con y sin disco) en
# conversaciones multi-turno. Se ejecuta en el M5 como root:
#   nohup setsid bash h069-campana.sh DIR_TRABAJO < /dev/null > log 2>&1 &
# Restaura produccion al terminar (trap) y deja un temporizador de seguridad
# (h069-deadman) que la restaura aunque este script muera.
set -u
DIR=${1:?falta dir de trabajo}
UNIT=llama-flashnext
DROPIN=/etc/systemd/system/$UNIT.service.d/80-h069.conf
CENTINELA=/etc/llama-guard.disable
CACHEDIR=/models/cache/gufo-h069
URL_BASE=http://127.0.0.1:18080
RESTAURA=/usr/local/bin/h069-restaura
SALIDA=$DIR/h069.jsonl
BRAZOS=${BRAZOS:-"A:4294967296:off B:8589934592:off C:4294967296:disk D:8589934592:disk"}

log() { echo "$(date '+%F %T') $*"; }

restaura() {
  log "restaurando produccion"
  "$RESTAURA"
  systemctl stop h069-deadman.timer 2>/dev/null || true
}
trap restaura EXIT

espera_listo() {
  local i
  for i in $(seq 1 90); do
    sleep 5
    if curl -sf -m 10 -o /dev/null "$URL_BASE/health" && \
       curl -sf -m 60 -o /dev/null "$URL_BASE/v1/chat/completions" -H 'Content-Type: application/json' \
         -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"hola"}],"max_tokens":2,"chat_template_kwargs":{"enable_thinking":false}}'; then
      log "listo en $((i*5)) s"; return 0
    fi
  done
  log "NO arranca"; return 1
}

escribe_dropin() {  # $1 ram_bytes  $2 off|disk
  local extra_v="" extra_a=""
  if [ "$2" = disk ]; then
    extra_v="-v $CACHEDIR:/cache:rw"
    extra_a="--cache-disk /cache --cache-disk-bytes 34359738368"
  fi
  cat > "$DROPIN" <<EOF
# H-069 (temporal): brazo de cache ram=$1 disco=$2. Lo quita h069-restaura.
[Service]
ExecStart=
ExecStart=/bin/bash -c '\\
  M=/models/gguf/qwen38-flash-next; \\
  exec /usr/bin/podman run --rm --name gufo-flashnext --log-driver passthrough \\
    --device /dev/kfd --device /dev/dri --group-add keep-groups \\
    --ulimit memlock=-1 --security-opt label=disable \\
    -v /models:/models:ro $extra_v -p 127.0.0.1:18080:8080 "\$GUFO_IMG" \\
    gufo serve --host 0.0.0.0 --port 8080 --sessions 2 llm \\
      -m \$\$M/UD-Q4_K_XL/Qwen3.8-Flash-Next-UD-Q4_K_XL-00001-of-00004.gguf \\
      --mmproj \$\$M/mmproj-BF16.gguf \\
      --mtp-model \$\$M/MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf --speculative mtp \\
      --context 262144 --cache-ram-bytes $1 $extra_a \\
      --served-model-name qwen3.8-flash-next'
EOF
}

reinicia() {
  systemctl daemon-reload
  # 4+ reinicios seguidos disparan el start-limit de systemd (visto en el primer intento)
  systemctl reset-failed "$UNIT" 2>/dev/null || true
  systemctl restart "$UNIT"
  espera_listo
}

mkdir -p "$DIR"
touch "$CENTINELA"
systemd-run --unit=h069-deadman --on-active=240min "$RESTAURA" >/dev/null 2>&1 || true
log "campana H-069 brazos: $BRAZOS"

for b in $BRAZOS; do
  IFS=: read -r nombre ram disco <<< "$b"
  log "== brazo $nombre ram=$ram disco=$disco =="
  rm -rf "$CACHEDIR"; mkdir -p "$CACHEDIR"
  # Gufo corre en podman rootless como uid 1000 DENTRO del contenedor (= un subuid
  # en el host): el directorio debe ser de ese uid o no puede crear su LOCK
  # ("invalid cache ownership lock"). chown a lasso NO basta (lasso = root del contenedor).
  chown "${PODMAN_USER:-lasso}:${PODMAN_USER:-lasso}" "$CACHEDIR"
  runuser -u "${PODMAN_USER:-lasso}" -- env XDG_RUNTIME_DIR=/run/user/1000 \
    podman unshare chown 1000:1000 "$CACHEDIR" || { log "no se pudo preparar $CACHEDIR"; exit 1; }
  escribe_dropin "$ram" "$disco"
  t0=$(date '+%F %T')
  reinicia || { log "brazo $nombre abortado"; continue; }
  journalctl --since "$t0" -o cat --no-pager | grep -E 'event=(ram_budget|load_completed)' | cut -c1-400 > "$DIR/arranque-$nombre.txt"
  python3 -u "$DIR/h069-cache-multiturno.py" --corpus "$DIR/corpus.md" --brazo "$nombre" \
    --fase rondas --estado "$DIR/estado-$nombre.json" --salida "$SALIDA" \
    || { log "bench fallido en brazo $nombre: campana abortada"; exit 1; }
  log "reinicio del servidor para la fase de disco"
  reinicia || { log "reinicio fallido en $nombre"; continue; }
  python3 -u "$DIR/h069-cache-multiturno.py" --corpus "$DIR/corpus.md" --brazo "$nombre" \
    --fase reinicio --estado "$DIR/estado-$nombre.json" --salida "$SALIDA" \
    || { log "fase reinicio fallida en brazo $nombre: campana abortada"; exit 1; }
  du -sb "$CACHEDIR" | awk -v n="$nombre" '{print "disco usado brazo " n ": " $1 " B"}'
done

log "campana terminada"
