#!/bin/bash
# H-076: A/B Gufo 0.41.0 vs 0.42.0 con Qwen4-35B-A3B UD-Q8_K_XL (misma receta que m5-qwen4q8-run:
# DFlash2, 2 sesiones). Comprueba el "+18 % de decodificación en Q8KXL" de las notas de 0.42.
# Corre EN EL M5. Para producción (centinela llama-guard) y la devuelve a Flash-Next al acabar.
set -u
OUT=${OUT:-$HOME/h076}; mkdir -p "$OUT"
I041=ghcr.io/gufo-org/toolboxes/gufo-runtime@sha256:d7dd91fb093320dd655deaf8bf8a6c58ae38e383aaf5272c774ccf6a6a0a15c3
I042=ghcr.io/gufo-org/toolboxes/gufo-runtime@sha256:da68a18fa6e9253d8ca1f1543c1a64fbcb3163004b234aff6e08d902399368cc
MP=/models/containers/storage/volumes/gufo-models/_data
PORT=18190
export XDG_RUNTIME_DIR=/run/user/1000
log() { echo "$(date +%H:%M:%S) $*" | tee -a "$OUT/runner.log"; }
restaura() {
  /usr/bin/podman rm -f gufo-h076 >/dev/null 2>&1
  sudo -n rm -f /etc/llama-guard.disable
  sudo -n /usr/local/bin/m5-model qwen >/dev/null 2>&1 || /usr/local/bin/m5-model qwen >/dev/null 2>&1
  log "produccion devuelta: $(systemctl is-active llama-flashnext)"
}
trap restaura EXIT
sudo -n touch /etc/llama-guard.disable
for u in llama-flashnext llama-uncensored llama-ds41 llama-qwen4 llama-qwen4abl; do sudo -n systemctl stop "$u" 2>/dev/null; done
sleep 5
for v in 041 042 041 042; do
  IMG=$I041; [ $v = 042 ] && IMG=$I042
  log "brazo $v: arrancando"
  /usr/bin/podman rm -f gufo-h076 >/dev/null 2>&1
  /usr/bin/podman run -d --rm --name gufo-h076 \
    --device /dev/kfd --device /dev/dri --group-add keep-groups \
    --ulimit memlock=-1 --security-opt label=disable \
    -v "$MP":/models:ro -v /models/gguf/qwen4-041:/nuevo:ro -v /models/gguf/qwen4-q8kxl:/q8:ro \
    -p 127.0.0.1:$PORT:8080 "$IMG" \
    gufo serve --host 0.0.0.0 --port 8080 --sessions 2 llm \
      -m /q8/UD-Q8_K_XL/Qwen4-35B-A3B-UD-Q8_K_XL-00001-of-00002.gguf \
      --speculative dflash2 --dflash-model /nuevo/Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf --context 65536 \
      --served-model-name q8 >/dev/null
  for i in $(seq 120); do curl -s -m3 127.0.0.1:$PORT/health | grep -q ok && break; sleep 3; done
  log "brazo $v: listo tras $((i*3)) s"
  python3 "$(dirname "$0")/h076-bench.py" "$v" "$PORT" >> "$OUT/crudo.jsonl" 2>>"$OUT/runner.log"
  /usr/bin/podman stop -t 20 gufo-h076 >/dev/null 2>&1; sleep 5
done
python3 - "$OUT/crudo.jsonl" <<'EOF' | tee -a "$OUT/runner.log"
import json, sys, statistics as s
rows = [json.loads(l) for l in open(sys.argv[1])]
for tipo in sorted({r["tipo"] for r in rows}):
    m = {v: s.median([r["tg"] for r in rows if r["tipo"] == tipo and r["v"] == v and not r["fria"]]) for v in ("041", "042")}
    print(f"{tipo:10s} 0.41 {m['041']:6.1f}  0.42 {m['042']:6.1f}  {100*(m['042']/m['041']-1):+5.1f} %")
tot = {v: s.median([r["tg"] for r in rows if r["v"] == v and not r["fria"]]) for v in ("041", "042")}
print(f"{'MEDIANA':10s} 0.41 {tot['041']:6.1f}  0.42 {tot['042']:6.1f}  {100*(tot['042']/tot['041']-1):+5.1f} %")
EOF
