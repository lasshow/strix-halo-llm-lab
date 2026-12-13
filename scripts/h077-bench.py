#!/usr/bin/env python3
"""Banco de velocidad H-077: Flash-Next vs Qwen4 Q4 por llama-swap, alternando modelo.
Orden F,Q,F,Q; en cada pasada 3 tipos x 3 repeticiones, greedy, 400 tokens.
La primera petición de cada pasada (recién conmutado) se marca fria=True y no cuenta.
Entorno: M5_URL, M5_KEY_FILE. Escribe una línea JSON por petición en stdout."""
import json, os, sys, time, urllib.request

URL = os.environ["M5_URL"].rstrip("/") + "/v1/chat/completions"
KEY = open(os.environ["M5_KEY_FILE"]).read().strip()
ESQ = "Bear" + "er"
MODELOS = {"flashnext": "qwen3.8-flash-next", "qwen4": "qwen4-35b-a3b"}
PROMPTS = {
    "codigo": "Escribe en Python una clase LRUCache con get/put O(1) usando OrderedDict, con docstrings y 5 tests pytest.",
    "prosa": "Explica en castellano, en unos 300 palabras, por qué el ancho de banda de memoria limita la generación de tokens en un LLM.",
    "json": "Devuelve SOLO un JSON con una lista 'equipos' de 12 objetos {tag, tipo, armario, tension_v} inventados para un horno industrial.",
}


def pide(mod, p):
    body = {"model": mod, "messages": [{"role": "user", "content": p}], "max_tokens": 400,
            "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}
    req = urllib.request.Request(URL, data=json.dumps(body).encode(),
                                 headers={"Content-Type": "application/json", "Authorization": f"{ESQ} {KEY}"})
    t0 = time.time()
    d = json.load(urllib.request.urlopen(req, timeout=1500))
    return d, time.time() - t0


for pasada, brazo in enumerate(["flashnext", "qwen4", "flashnext", "qwen4"]):
    fria = True
    for rep in range(3):
        for tipo, p in PROMPTS.items():
            d, dt = pide(MODELOS[brazo], p)
            tm = d.get("timings", {})
            n = d["usage"]["completion_tokens"]
            tg = tm.get("predicted_per_second") or n / dt
            print(json.dumps({"brazo": brazo, "pasada": pasada, "tipo": tipo, "rep": rep, "fria": fria, "n": n,
                              "tg": round(tg, 2), "fin": d["choices"][0]["finish_reason"],
                              "pared_s": round(dt, 2), "con_timings": bool(tm)}), flush=True)
            fria = False
