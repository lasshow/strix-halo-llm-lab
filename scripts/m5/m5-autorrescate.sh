#!/bin/bash
# m5-autorrescate — escalera de recuperacion del M5 SIN Iker delante.
# Corre DENTRO del M5 por timer cada 5 min. Silencio = todo bien.
#
# Escalera (contador en /var/lib/m5-autorrescate/fallos):
#   4 fallos (~20 min)  -> reinicia el motor: llama-swap + m5-model qwen
#   8 fallos (~40 min)  -> reinicio duro de la maquina (el limpio se cuelga con un D del driver)
#
# No cuenta fallo si el M5 esta ocupado a proposito (job de brush, actualizador nocturno).
set -u

DIR=${M5_RESCATE_DIR:-/var/lib/m5-autorrescate}
BASE=${M5_RESCATE_BASE:-http://127.0.0.1:8080}
EST=$DIR/fallos
LOG=$DIR/log
mkdir -p "$DIR"

log() { echo "$(date '+%F %T') $*" >> "$LOG"; }

# --- excusas legitimas: no es una averia ---
# (M5_RESCATE_TEST=1 las salta: solo para probar la escalera)
if [ "${M5_RESCATE_TEST:-0}" != 1 ]; then
# Solo jobs de brush y el actualizador nocturno. NO se usa 'm5-ocupado todo'
# a proposito: ese modo trata el centinela /etc/llama-guard.disable como excusa
# permanente, y un centinela olvidado es justo lo que deja el M5 muerto sin que
# nadie lo levante. Aqui el centinela solo vale como excusa durante 2 h.
if MOT=$(/usr/local/bin/m5-ocupado brush); then
    echo 0 > "$EST"
    exit 0
fi
if systemctl is-active -q m5-engines-update.service; then
    echo 0 > "$EST"
    exit 0
fi
C=/etc/llama-guard.disable
if [ -e "$C" ] && [ $(( $(date +%s) - $(stat -c %Y "$C") )) -lt 7200 ]; then
    exit 0   # ventana de pruebas reciente: ni cuenta ni resetea
fi
if [ -e /run/llama-guard.swap-pause ]; then
    exit 0   # conmutacion de modelo en curso: ni cuenta ni resetea
fi
fi

# --- prueba de vida REAL: un chat, no el puerto ---
KEY=$(grep -oP '(?<=^M5_KEY_QWEN=).*' /etc/llama-server/llama-swap.env 2>/dev/null | tr -d '"' | head -1)
MODELO=$(curl -s -m 10 -H "Authorization: Bearer $KEY" "$BASE/running" \
         | grep -oP '(?<="model":")[^"]+' | head -1)
[ -z "$MODELO" ] && MODELO=qwen3.8-flash-next

RESP=$(curl -s -m 120 -H "Authorization: Bearer $KEY" -H 'Content-Type: application/json' \
        -d "{\"model\":\"$MODELO\",\"messages\":[{\"role\":\"user\",\"content\":\"di ok\"}],\"max_tokens\":16}" \
        "$BASE/v1/chat/completions" 2>/dev/null)

if echo "$RESP" | grep -q '"finish_reason"'; then
    N=$(cat "$EST" 2>/dev/null || echo 0)
    [ "$N" -gt 0 ] 2>/dev/null && log "recuperado tras $N fallos (modelo $MODELO)"
    echo 0 > "$EST"
    exit 0
fi

# --- fallo ---
N=$(cat "$EST" 2>/dev/null || echo 0)
case "$N" in ''|*[!0-9]*) N=0 ;; esac
N=$((N + 1))
echo "$N" > "$EST"
log "fallo $N (modelo esperado $MODELO)"

if [ "$N" -eq 4 ]; then
    log 'escalon 1: reiniciando llama-swap y devolviendo produccion a qwen'
    rm -f /etc/llama-guard.disable /run/llama-guard.swap-pause
    systemctl reset-failed llama-swap llama-flashnext 2>/dev/null
    systemctl restart llama-swap
    sleep 5
    /usr/local/bin/m5-model qwen >> "$LOG" 2>&1
elif [ "$N" -ge 8 ]; then
    # Guarda anti-bucle: como maximo un reinicio duro cada 6 h.
    ULT=$DIR/ultimo-reboot
    AHORA=$(date +%s)
    ANT=$(cat "$ULT" 2>/dev/null || echo 0)
    case "$ANT" in ''|*[!0-9]*) ANT=0 ;; esac
    if [ $((AHORA - ANT)) -lt 21600 ]; then
        log 'escalon 2 OMITIDO: ya hubo un reinicio duro hace menos de 6 h'
        exit 0
    fi
    log 'escalon 2: reinicio duro de la maquina'
    echo "$AHORA" > "$ULT"
    echo 0 > "$EST"
    sync
    ${REBOOT_CMD:-/usr/sbin/reboot} --force --force
fi
exit 0
