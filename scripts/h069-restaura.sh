#!/bin/bash
# H-069: devuelve llama-flashnext a produccion (quita el drop-in del experimento,
# el centinela de llama-guard y la cache de disco temporal) y comprueba que sirve.
UNIT=llama-flashnext
rm -f /etc/systemd/system/$UNIT.service.d/80-h069.conf
rm -f /etc/llama-guard.disable
systemctl daemon-reload
systemctl restart $UNIT
for i in $(seq 1 90); do
  sleep 5
  if curl -sf -o /dev/null http://127.0.0.1:18080/v1/chat/completions -H 'Content-Type: application/json' \
       -d '{"model":"qwen3.8-flash-next","messages":[{"role":"user","content":"hola"}],"max_tokens":2,"chat_template_kwargs":{"enable_thinking":false}}'; then
    echo "produccion OK en $((i*5)) s"
    rm -rf /models/cache/gufo-h069
    exit 0
  fi
done
echo "produccion NO responde tras restaurar" >&2
exit 1
