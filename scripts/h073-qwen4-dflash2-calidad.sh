#!/bin/bash
# H-073: misma bateria de calidad de H-072 (27 pruebas + verificacion de codigo) contra Qwen4 Q4
# servido por Gufo 0.41.0 con DFlash2, para comprobar que el drafter no cambia la calidad.
set -u
LAB=$HOME/strix-halo-llm-lab
SSH="ssh -o BatchMode=yes -o ConnectTimeout=15 ${M5_SSH:?define M5_SSH}"
URL=${M5_URL:?define M5_URL}
KEYF=${M5_KEY_FILE:?define M5_KEY_FILE}
L=$LAB/benchmarks/h073-qwen4-dflash2-20261209
mkdir -p $L
E=qwen4-gufo-0410-dflash2
log() { echo "$(date +%H:%M:%S) $*" | tee -a $L/runner.log; }
carga() {
  curl -s -m 900 -o /dev/null -w "%{http_code}" $URL/v1/chat/completions \
    -H "Authorization: Bearer $(cat $KEYF)" -H 'Content-Type: application/json' \
    -d "{\"model\":\"$1\",\"messages\":[{\"role\":\"user\",\"content\":\"hola\"}],\"max_tokens\":8,\"chat_template_kwargs\":{\"enable_thinking\":false}}"
}
trap 'log "vuelta Flash-Next $(carga qwen3.8-flash-next)"; $SSH "sudo -n rm -f /etc/llama-guard.disable"' EXIT

log "INICIO"; $SSH 'sudo -n touch /etc/llama-guard.disable'
log "carga qwen4 $(carga qwen4-35b-a3b)"
$SSH 'sudo -n journalctl -u llama-qwen4 -n 400 --no-pager' | grep -oE 'speculative=[a-z0-9]+' | sort | uniq -c > $L/speculative.txt
( cd $LAB && LLAMA_MODEL=qwen4-35b-a3b python3 -u scripts/bench-calidad.py --url $URL --keyfile $KEYF \
    --etiqueta $E --sin-razonamiento > $L/bateria-$E.txt 2>&1 ); log "bateria rc=$?"
cp $LAB/private/resp-$E.json $L/ 2>/dev/null
( cd $LAB && python3 -u scripts/verifica-codigo.py --etiqueta $E > $L/verif-$E.txt 2>&1 ); log "verif rc=$?"
cp $LAB/private/verif-$E.json $L/ 2>/dev/null
log "FIN"
