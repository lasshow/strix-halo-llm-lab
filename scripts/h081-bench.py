#!/usr/bin/env python3
"""Banco H-081: Crucible (Qwen4 EXL3 / NemoChonk Nano) frente a Gufo (Flash-Next / Qwen4) en el M5.

Dos modos, una línea JSON por medida en stdout:
  velocidad    3 tipos (codigo, prosa, json) x 4 repeticiones, greedy, 400 tokens, 1 petición a la vez.
               La primera petición de la tanda es fria=True y no cuenta.
  concurrencia N peticiones simultáneas (N = 1, 2, 4) del prompt de código, 400 tokens;
               se mide el reparto real (tokens totales / tiempo de pared) y la mediana por petición.

Uso: h081-bench.py <modo> --url URL --modelo MODELO --brazo ETIQUETA [--keyfile F]
El tg por petición sale de timings.predicted_per_second si el motor lo da (Gufo y Crucible lo dan);
si no, tokens / pared (y se marca con_timings=False).
"""
import argparse, json, os, statistics, threading, time, urllib.request

PROMPTS = {
    "codigo": "Escribe en Python una clase LRUCache con get/put O(1) usando OrderedDict, con docstrings y 5 tests pytest.",
    "prosa": "Explica en castellano, en unos 300 palabras, por qué el ancho de banda de memoria limita la generación de tokens en un LLM.",
    "json": "Devuelve SOLO un JSON con una lista 'equipos' de 12 objetos {tag, tipo, armario, tension_v} inventados para un horno industrial.",
}
ESQ = "Bear" + "er"


def pide(a, prompt):
    body = {"model": a.modelo, "messages": [{"role": "user", "content": prompt}], "max_tokens": 400,
            "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}
    h = {"Content-Type": "application/json"}
    if a.keyfile and os.path.exists(os.path.expanduser(a.keyfile)):
        h["Authorization"] = f"{ESQ} {open(os.path.expanduser(a.keyfile)).read().strip()}"
    req = urllib.request.Request(a.url.rstrip("/") + "/v1/chat/completions", data=json.dumps(body).encode(), headers=h)
    t0 = time.time()
    d = json.load(urllib.request.urlopen(req, timeout=1800))
    dt = time.time() - t0
    tm = d.get("timings") or {}
    n = d["usage"]["completion_tokens"]
    txt = d["choices"][0]["message"].get("content") or ""
    return {"n": n, "tg": round(tm.get("predicted_per_second") or n / dt, 2), "pared_s": round(dt, 2),
            "fin": d["choices"][0]["finish_reason"], "con_timings": bool(tm),
            "json_valido": json_ok(txt) if "JSON" in prompt else None,
            "razonamiento_chars": len(d["choices"][0]["message"].get("reasoning_content") or ""),
            "texto": txt[:160]}


def json_ok(txt):
    t = txt.strip()
    if t.startswith("```"):
        t = t.split("\n", 1)[1].rsplit("```", 1)[0]
    try:
        return isinstance(json.loads(t).get("equipos"), list)
    except Exception:
        return False


def velocidad(a):
    fria = True
    for rep in range(4):
        for tipo, p in PROMPTS.items():
            r = pide(a, p)
            r.update({"modo": "velocidad", "brazo": a.brazo, "tipo": tipo, "rep": rep, "fria": fria})
            print(json.dumps(r, ensure_ascii=False), flush=True)
            fria = False


def concurrencia(a):
    pide(a, "hola")  # calienta
    for n in (1, 2, 4):
        res, err = [], []

        def hilo():
            try:
                res.append(pide(a, PROMPTS["codigo"]))
            except Exception as e:  # se cuenta, no se oculta
                err.append(repr(e))
        hs = [threading.Thread(target=hilo) for _ in range(n)]
        t0 = time.time()
        [h.start() for h in hs]
        [h.join() for h in hs]
        pared = time.time() - t0
        tot = sum(r["n"] for r in res)
        print(json.dumps({"modo": "concurrencia", "brazo": a.brazo, "n_simultaneas": n, "ok": len(res),
                          "errores": err, "tokens_totales": tot, "pared_s": round(pared, 2),
                          "agregado_tps": round(tot / pared, 1) if pared else None,
                          "mediana_por_peticion_tps": statistics.median(r["tg"] for r in res) if res else None},
                         ensure_ascii=False), flush=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("modo", choices=["velocidad", "concurrencia"])
    ap.add_argument("--url", required=True)
    ap.add_argument("--modelo", required=True)
    ap.add_argument("--brazo", required=True)
    ap.add_argument("--keyfile", default="")
    a = ap.parse_args()
    (velocidad if a.modo == "velocidad" else concurrencia)(a)
