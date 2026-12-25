"""Banco Qwen4 en el PC de casa. Mismas preguntas y métrica que H-077 (M5), más contexto largo."""
import json, sys, time, urllib.request, ast, re
brazo, url = sys.argv[1], "http://127.0.0.1:18080/v1/chat/completions"
P = {"codigo": "Escribe en Python una clase LRUCache con get/put O(1) usando OrderedDict, con docstrings y 5 tests pytest.",
     "prosa": "Explica en castellano, en unos 300 palabras, por qué el ancho de banda de memoria limita la generación de tokens en un LLM.",
     "json": "Devuelve SOLO un JSON con una lista 'equipos' de 12 objetos {tag, tipo, armario, tension_v} inventados para un horno industrial."}
def pide(p, n=400):
    b = {"messages": [{"role": "user", "content": p}], "max_tokens": n, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}}
    t = time.time()
    d = json.load(urllib.request.urlopen(urllib.request.Request(url, json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=1500))
    return d, time.time() - t
def apunta(tipo, rep, d, dt, **k):
    t = d.get("timings", {}); g = lambda c: round(t.get(c) or 0, 1)
    print(json.dumps({"brazo": brazo, "tipo": tipo, "rep": rep, "n": d["usage"]["completion_tokens"], "prompt": d["usage"]["prompt_tokens"],
        "pp_n": t.get("prompt_n"), "pp": g("prompt_per_second"), "tg": g("predicted_per_second"), "borrador": t.get("draft_n"),
        "aceptados": t.get("draft_n_accepted"), "fin": d["choices"][0]["finish_reason"], "pared_s": round(dt, 2), **k}, ensure_ascii=False), flush=True)
d, dt = pide("Di hola.", 16); apunta("calentamiento", -1, d, dt)
for rep in range(3):
    for tipo, p in P.items():
        d, dt = pide(p); txt = d["choices"][0]["message"]["content"] or ""
        apunta(tipo, rep, d, dt, vacio=not txt.strip())
C = open("corpus.txt", encoding="utf-8").read()
for obj in (30000, 100000):
    c = C[: int(obj * 3.6)]; m = int(len(c) * .4)
    p = f"[lectura {obj}]\n" + c[:m] + "\n\nNota de taller: el código del armario 7 es ZORZAL-4182.\n\n" + c[m:] + \
        "\n\nPrimero di cuál es el código del armario 7. Después resume en castellano, en unas 200 palabras, de qué trata el documento."
    d, dt = pide(p); apunta(f"largo{obj//1000}k", 0, d, dt, aguja="ZORZAL-4182" in (d["choices"][0]["message"]["content"] or ""))
