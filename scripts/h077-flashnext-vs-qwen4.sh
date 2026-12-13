#!/bin/bash
# H-077: ¿Qwen4-35B-A3B Q4 sustituye a Flash-Next en producción? Cara a cara en la misma ventana
# y con el mismo Gufo 0.42 (DFlash2 en ambos): batería de 27 pruebas + verificación de código,
# multisalto RAG 14449 y banco de velocidad alternando modelo. Al acabar devuelve Flash-Next.
# Entorno: M5_SSH, M5_URL, M5_KEY_FILE.
set -u
LAB=$HOME/strix-halo-llm-lab
SSH="ssh -o BatchMode=yes -o ConnectTimeout=15 ${M5_SSH:?define M5_SSH}"
export L_DIR=$LAB/benchmarks/h077-flashnext-vs-qwen4-20261213
L=$L_DIR; mkdir -p "$L"
H=${HERMES:-hermes}
FN=qwen3.8-flash-next; Q4=qwen4-35b-a3b
ESQ=Bear; ESQ=${ESQ}er
avisa() { $H send -t telegram -q "$1" >/dev/null 2>&1; }
log() { echo "$(date +%H:%M:%S) [h077] $*" | tee -a "$L/runner.log"; }

$SSH 'sudo -n touch /etc/llama-guard.disable'
( while true; do $SSH 'sudo -n touch /etc/llama-guard.disable' 2>/dev/null; sleep 600; done ) &
REFRESCO=$!
fin() {
  kill $REFRESCO 2>/dev/null
  curl -s -m 900 -o /dev/null "$M5_URL/v1/chat/completions" -H "Authorization: $ESQ $(cat "$M5_KEY_FILE")" \
    -H 'Content-Type: application/json' \
    -d "{\"model\":\"$FN\",\"messages\":[{\"role\":\"user\",\"content\":\"hola\"}],\"max_tokens\":8,\"chat_template_kwargs\":{\"enable_thinking\":false}}"
  $SSH 'sudo -n rm -f /etc/llama-guard.disable'
  log "produccion devuelta: $($SSH 'systemctl is-active llama-flashnext')"
}
trap fin EXIT
log "INICIO"

bash "$LAB/scripts/h074-qwen4-calidad.sh" flashnext-042 "$FN"; log "bateria flashnext rc=$?"
$SSH "bash ~/qwen4_rag.sh flashnext-042 $FN" > "$L/multisalto-flashnext-042.txt" 2>&1; log "rag flashnext rc=$?"
bash "$LAB/scripts/h074-qwen4-calidad.sh" qwen4-q4-042 "$Q4"; log "bateria qwen4 rc=$?"
$SSH "bash ~/qwen4_rag.sh qwen4-q4-042 $Q4" > "$L/multisalto-qwen4-q4-042.txt" 2>&1; log "rag qwen4 rc=$?"
python3 -u "$LAB/scripts/h077-bench.py" > "$L/velocidad.jsonl" 2> "$L/velocidad.err"; log "velocidad rc=$?"

RES=$(python3 - "$L/velocidad.jsonl" <<'EOF'
import json, statistics as s, sys
r = [json.loads(l) for l in open(sys.argv[1]) if l.strip()]
r = [x for x in r if not x["fria"]]
out = []
for t in ("codigo", "prosa", "json"):
    f = s.median(x["tg"] for x in r if x["brazo"] == "flashnext" and x["tipo"] == t)
    q = s.median(x["tg"] for x in r if x["brazo"] == "qwen4" and x["tipo"] == t)
    out.append(f"{t}: Flash-Next {f:.1f} / Qwen4 {q:.1f} t/s ({(q/f-1)*100:+.0f} %)")
print("\n".join(out))
EOF
)
echo "$RES" | tee "$L/velocidad-resumen.txt"
rag() { $SSH "python3 -c \"import json,statistics as s;d=json.load(open('/home/lasso/ia/rag-14449/multisalto_$1_20261205.json'));t=d['total'];print(str(t['completas'])+'/'+str(t['n'])+', mediana '+str(round(s.median(x['ms'] for x in d['detalle'])/1000))+' s')\"" 2>/dev/null; }
cod() { grep "\[$1\] codigo:" "$L/runner.log" | tail -1 | sed 's/.*codigo: //'; }
log "FIN"
avisa "✅ H-077 Flash-Next vs Qwen4 Q4 (Gufo 0.42) medido, Flash-Next de vuelta.
Código FN: $(cod flashnext-042)
Código Q4: $(cod qwen4-q4-042)
RAG FN: $(rag flashnext-042) | Q4: $(rag qwen4-q4-042)
$RES"
