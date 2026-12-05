#!/bin/bash
# Prueba de calidad completa Qwen4 vs Flash-Next (05-dic-2026). Corre como unidad systemd --user.
# Fases: A Flash-Next (Gufo) | B Qwen4 Q4 (Gufo) | C Qwen4 Q8 (llama.cpp) -> verificacion de codigo.
set -u
LAB=$HOME/strix-halo-llm-lab
SSH="ssh -o BatchMode=yes -o ConnectTimeout=15 ${M5_SSH:?define M5_SSH}"
L=$LAB/benchmarks/h072-qwen4-calidad-20261205
mkdir -p $L
URL=${M5_URL:?define M5_URL}
H=${HERMES:-hermes}
avisa() { $H send -t telegram -q "$1" >/dev/null 2>&1; }
log() { echo "$(date +%H:%M:%S) $*" | tee -a $L/runner.log; }
centinela() { $SSH 'sudo -n touch /etc/llama-guard.disable'; }
carga() {  # fuerza que llama-swap cargue el modelo $1
  curl -s -m 900 -o /dev/null -w "%{http_code}" $URL/v1/chat/completions \
    -H "Authorization: Bearer $(cat ${M5_KEY_FILE:?define M5_KEY_FILE})" -H 'Content-Type: application/json' \
    -d "{\"model\":\"$1\",\"messages\":[{\"role\":\"user\",\"content\":\"hola\"}],\"max_tokens\":8,\"chat_template_kwargs\":{\"enable_thinking\":false}}"
}
bateria() {  # etiqueta url modelo
  ( cd $LAB && LLAMA_MODEL=$3 python3 -u scripts/bench-calidad.py --url $2 --etiqueta $1 --sin-razonamiento \
      > $L/bateria-$1.txt 2>&1 ); log "bateria $1 rc=$?"
  cp $LAB/private/resp-$1.json $L/ 2>/dev/null
}
rag() {  # etiqueta modelo
  $SSH "bash /home/lasso/qwen4_rag.sh $1 $2" > $L/multisalto-$1.txt 2>&1; log "multisalto $1 rc=$?"
}
nota_rag() { python3 -c "
import json,re,sys
t=open('$L/multisalto-$1.txt').read()
m=re.search(r'\"total\": *(\{[^}]*\}|\"[^\"]*\"|[0-9./ ]+)',t)
print(m.group(1) if m else 'sin dato')"; }

trap 'centinela; $SSH "sudo -n bash /home/lasso/qwen4_q8.sh stop" >/dev/null 2>&1; carga qwen3.8-flash-next >/dev/null; $SSH "sudo -n rm -f /etc/llama-guard.disable"' EXIT

log "INICIO"; centinela
avisa "Empiezo la prueba de calidad Qwen4 vs Flash-Next (27 pruebas + 35 preguntas RAG 14449 a cada uno, y las 27 a Qwen4 Q8). ~1-1,5 h; el chat del M5 va saltando de modelo mientras dure."

log "Fase A: Flash-Next"; log "carga $(carga qwen3.8-flash-next)"
bateria fn-0400 $URL qwen3.8-flash-next
rag fn qwen3.8-flash-next
avisa "Calidad 1/3 Flash-Next hecho: RAG 14449 $(nota_rag fn)"

log "Fase B: Qwen4 Q4 Gufo"; centinela; log "carga $(carga qwen4-35b-a3b)"
bateria qwen4-gufo-0400 $URL qwen4-35b-a3b
centinela
rag qwen4 qwen4-35b-a3b
avisa "Calidad 2/3 Qwen4 hecho: RAG 14449 $(nota_rag qwen4)"

log "Fase C: Qwen4 Q8 llama.cpp"; centinela
$SSH "sudo -n bash /home/lasso/qwen4_q8.sh start" >> $L/runner.log 2>&1
ssh -o BatchMode=yes -N -L 18096:127.0.0.1:18096 ${M5_SSH:?define M5_SSH} & TUN=$!
sleep 3
bateria qwen4-q8-llamacpp http://127.0.0.1:18096 qwen4-q8
kill $TUN
$SSH "sudo -n bash /home/lasso/qwen4_q8.sh stop" >> $L/runner.log 2>&1
log "vuelta Flash-Next $(carga qwen3.8-flash-next)"
$SSH "sudo -n rm -f /etc/llama-guard.disable"

log "Verificacion de codigo"
RES=""
for e in fn-0400 qwen4-gufo-0400 qwen4-q8-llamacpp; do
  ( cd $LAB && python3 -u scripts/verifica-codigo.py --etiqueta $e > $L/verif-$e.txt 2>&1 ); log "verif $e rc=$?"
  cp $LAB/private/verif-$e.json $L/ 2>/dev/null
  RES="$RES
- $e: pasan $(grep -oP 'PASA LAS PRUEBAS\s+\K[0-9]+' $L/verif-$e.txt), compilan sin pruebas $(grep -oP 'COMPILA \(sin pruebas\)\s+\K[0-9]+' $L/verif-$e.txt), fallan $(grep -oP 'COMPILA PERO FALLA\s+\K[0-9]+' $L/verif-$e.txt), no compilan $(grep -oP 'NO COMPILA\s+\K[0-9]+' $L/verif-$e.txt)"
done
log "FIN"
avisa "Calidad 3/3 terminado ✅ Flash-Next vuelve a producción. Código que compila y pasa pruebas:$RES
Me falta corregir a mano el resto (razonamiento, idiomas, JSON): pídemelo y te doy el veredicto."
