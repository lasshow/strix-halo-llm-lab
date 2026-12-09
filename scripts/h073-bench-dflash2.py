#!/usr/bin/env python3
"""Banco Qwen4 MTP vs DFlash2 (Gufo 0.41.0). Uso: bench_dflash2.py <brazo> <salida.jsonl>
Habla con 127.0.0.1:18091 (contenedor de prueba, sin clave)."""
import json, os, sys, time, urllib.request, statistics, threading, hashlib, glob

URL = "http://127.0.0.1:18091/v1/chat/completions"
BRAZO, SALIDA = sys.argv[1], sys.argv[2]

CORTOS = {
    "codigo": "Escribe en Python una función que fusione intervalos solapados de una lista de tuplas (inicio, fin), con docstring y 4 asserts de prueba. Solo el código.",
    "json": "Devuelve SOLO un JSON con 8 objetos: herramientas de taller con campos nombre, uso, precio_eur (número), peso_kg (número) y categoria.",
    "sql": "Escribe una consulta SQL para PostgreSQL que, de las tablas pedidos(id, cliente_id, fecha, total) y clientes(id, nombre, pais), saque los 5 clientes con más facturación por país en 2026 usando funciones ventana. Explica cada parte brevemente.",
    "prosa": "Explica en castellano, en unos 300 palabras, cómo funciona un horno de fusión de aluminio y por qué importa la temperatura del baño.",
    "creativo": "Escribe un relato corto (unas 300 palabras) sobre un técnico que repara un robot en una fábrica de Bilbao una noche de lluvia.",
}

def doc_largo(objetivo_chars=110000):
    partes = []
    for f in sorted(glob.glob(os.path.expanduser("~/strix-halo-llm-lab/**/*.md"), recursive=True)):
        try:
            partes.append(open(f, encoding="utf-8", errors="ignore").read())
        except Exception:
            pass
        if sum(map(len, partes)) > objetivo_chars:
            break
    return "".join(partes)[:objetivo_chars]

def pedir(prompt, max_tokens=384):
    body = json.dumps({
        "model": "qwen4-35b-a3b", "messages": [{"role": "user", "content": prompt}],
        "max_tokens": max_tokens, "temperature": 0, "stream": True,
        "reasoning_effort": "off", "chat_template_kwargs": {"enable_thinking": False},
        "stream_options": {"include_usage": True},
    }).encode()
    req = urllib.request.Request(URL, body, {"Content-Type": "application/json"})
    t0 = time.time(); t1 = None; texto = []; uso = None; fin = None
    with urllib.request.urlopen(req, timeout=1800) as r:
        for linea in r:
            linea = linea.strip()
            if not linea.startswith(b"data:"):
                continue
            d = linea[5:].strip()
            if d == b"[DONE]":
                break
            j = json.loads(d)
            if j.get("usage"):
                uso = j["usage"]
            for c in j.get("choices", []):
                delta = c.get("delta", {}).get("content")
                if delta:
                    if t1 is None:
                        t1 = time.time()
                    texto.append(delta)
                if c.get("finish_reason"):
                    fin = c["finish_reason"]
    t2 = time.time()
    txt = "".join(texto)
    ntok = (uso or {}).get("completion_tokens") or 0
    npr = (uso or {}).get("prompt_tokens") or 0
    dec = (ntok - 1) / (t2 - t1) if t1 and t2 > t1 and ntok > 1 else None
    return {"ntok": ntok, "prompt_tok": npr, "ttft_s": round((t1 or t2) - t0, 2),
            "tg": round(dec, 1) if dec else None, "fin": fin,
            "sha": hashlib.sha256(txt.encode()).hexdigest()[:12], "texto": txt}

def escribir(fila):
    fila["brazo"] = BRAZO
    with open(SALIDA, "a") as f:
        f.write(json.dumps(fila, ensure_ascii=False) + "\n")

pedir("Hola, di una frase.", 32)  # calentamiento
for rep in range(2):
    for nombre, p in CORTOS.items():
        r = pedir(p); r.update(prueba=nombre, rep=rep, usuarios=1); escribir(r)
        print(BRAZO, nombre, rep, r["tg"], r["ntok"], r["sha"], flush=True)

# 2 usuarios a la vez: agregado
for rep in range(2):
    res = {}
    def hilo(n, p):
        res[n] = pedir(p)
    ini = time.time()
    hs = [threading.Thread(target=hilo, args=(n, CORTOS[n])) for n in ("codigo", "prosa")]
    [h.start() for h in hs]; [h.join() for h in hs]
    dur = time.time() - ini
    agg = sum(r["ntok"] for r in res.values()) / dur
    escribir({"prueba": "2usuarios", "rep": rep, "usuarios": 2, "agregado": round(agg, 1),
              "tg_cada": {k: v["tg"] for k, v in res.items()}})
    print(BRAZO, "2usuarios", rep, round(agg, 1), flush=True)

doc = open("/models/gguf/qwen4-041/doc_largo.txt", encoding="utf-8").read()
r = pedir("Resume en 10 puntos el siguiente documento técnico:\n\n" + doc, 512)
r.update(prueba="resumen_largo", rep=0, usuarios=1); escribir(r)
print(BRAZO, "resumen_largo", r["prompt_tok"], r["ttft_s"], r["tg"], r["sha"], flush=True)
