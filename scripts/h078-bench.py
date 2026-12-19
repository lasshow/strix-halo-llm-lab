#!/usr/bin/env python3
"""H-078: velocidad de UN modelo DeepSeek por llama-swap (3 tipos x 3 repeticiones, greedy, 400 tok).
La primera peticion es fria y no cuenta. Uso: h078-bench.py <brazo> <modelo>. Entorno: M5_URL, M5_KEY_FILE."""
import json, os, sys, time, urllib.request
URL = os.environ["M5_URL"].rstrip("/") + "/v1/chat/completions"
KEY = open(os.path.expanduser(os.environ["M5_KEY_FILE"])).read().strip()
ESQ = "Bear" + "er"
brazo, mod = sys.argv[1], sys.argv[2]
PROMPTS = {
    "codigo": "Escribe en Python una clase LRUCache con get/put O(1) usando OrderedDict, con docstrings y 5 tests pytest.",
    "prosa": "Explica en castellano, en unos 300 palabras, por qué el ancho de banda de memoria limita la generación de tokens en un LLM.",
    "json": "Devuelve SOLO un JSON con una lista 'equipos' de 12 objetos {tag, tipo, armario, tension_v} inventados para un horno industrial.",
}
fria = True
for rep in range(3):
    for tipo, p in PROMPTS.items():
        body = {"model": mod, "messages": [{"role": "user", "content": p}], "max_tokens": 400,
                "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}
        req = urllib.request.Request(URL, data=json.dumps(body).encode(),
                                     headers={"Content-Type": "application/json", "Authorization": f"{ESQ} {KEY}"})
        t0 = time.time()
        try:
            d = json.load(urllib.request.urlopen(req, timeout=1800))
        except Exception as e:
            print(json.dumps({"brazo": brazo, "tipo": tipo, "rep": rep, "error": str(e)[:200]}), flush=True); continue
        dt = time.time() - t0
        tm = d.get("timings", {}); n = d["usage"]["completion_tokens"]
        print(json.dumps({"brazo": brazo, "tipo": tipo, "rep": rep, "fria": fria, "n": n,
                          "tg": round(tm.get("predicted_per_second") or n / dt, 2),
                          "pp": round(tm.get("prompt_per_second", 0) or 0, 1),
                          "fin": d["choices"][0]["finish_reason"], "pared_s": round(dt, 2),
                          "con_timings": bool(tm)}), flush=True)
        fria = False
