#!/usr/bin/env python3
"""Banco de decodificación H-076: 3 tipos de prompt x 3 repeticiones, greedy, 400 tokens.
La primera petición de cada brazo se marca fria=True y no cuenta. Imprime una línea JSON por petición."""
import json, sys, time, urllib.request

V, PORT = sys.argv[1], sys.argv[2]
PROMPTS = {
    "codigo": "Escribe en Python una clase LRUCache con get/put O(1) usando OrderedDict, con docstrings y 5 tests pytest.",
    "prosa": "Explica en castellano, en unos 300 palabras, por qué el ancho de banda de memoria limita la generación de tokens en un LLM.",
    "json": "Devuelve SOLO un JSON con una lista 'equipos' de 12 objetos {tag, tipo, armario, tension_v} inventados para un horno industrial.",
}
fria = True
for rep in range(3):
    for tipo, p in PROMPTS.items():
        body = {"model": "q8", "messages": [{"role": "user", "content": p}], "max_tokens": 400,
                "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}
        req = urllib.request.Request(f"http://127.0.0.1:{PORT}/v1/chat/completions",
                                     data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
        t0 = time.time()
        d = json.load(urllib.request.urlopen(req, timeout=600))
        dt = time.time() - t0
        tm = d.get("timings", {})
        n = d["usage"]["completion_tokens"]
        tg = tm.get("predicted_per_second") or n / dt
        print(json.dumps({"v": V, "tipo": tipo, "rep": rep, "fria": fria, "n": n, "tg": round(tg, 2),
                          "fin": d["choices"][0]["finish_reason"], "pared_s": round(dt, 2),
                          "con_timings": bool(tm)}), flush=True)
        fria = False
