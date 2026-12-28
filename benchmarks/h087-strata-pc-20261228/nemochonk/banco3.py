"""Mismas preguntas que banco.py, pero cronometradas desde fuera (streaming), igual para llama.cpp y Strata.
tg = tokens tras el primero / segundos tras el primero; pp = tokens de entrada / segundos hasta el primero."""
import json, sys, time, urllib.request, ast, re, os
brazo, puerto = sys.argv[1], sys.argv[2]
D = os.path.dirname(os.path.abspath(__file__)); url = f"http://127.0.0.1:{puerto}/v1/chat/completions"
P = {"codigo": "Escribe en Python una clase LRUCache con get/put O(1) usando OrderedDict, con docstrings y 5 tests pytest.",
     "prosa": "Explica en castellano, en unos 300 palabras, por qué el ancho de banda de memoria limita la generación de tokens en un LLM.",
     "json": "Devuelve SOLO un JSON con una lista 'equipos' de 12 objetos {tag, tipo, armario, tension_v} inventados para un horno industrial."}
def pide(p, n):
    b = {"model": os.environ.get("MODELO","qwen4-35b-a3b"), "messages": [{"role": "user", "content": p}], "max_tokens": n, "temperature": 0, "stream": True,
         "stream_options": {"include_usage": True}, "chat_template_kwargs": {"enable_thinking": False}, **({"reasoning_effort": os.environ["ESFUERZO"]} if os.environ.get("ESFUERZO") else {})}
    t0 = time.time(); t1 = t2 = None; txt = raz = ""; u = {}; tm = {}; fin = None
    r = urllib.request.urlopen(urllib.request.Request(url, json.dumps(b).encode(), {"Content-Type": "application/json", "Authorization": "Bearer x"}), timeout=1500)
    for l in r:
        if not l.startswith(b"data: ") or b"[DONE]" in l: continue
        e = json.loads(l[6:]); u = e.get("usage") or u; tm = e.get("timings") or tm
        for c in e.get("choices") or []:
            d = c.get("delta") or {}; a, z = d.get("content") or "", d.get("reasoning_content") or d.get("reasoning") or ""
            fin = c.get("finish_reason") or fin
            if a or z: t2 = time.time(); t1 = t1 or t2; txt += a; raz += z
    return txt, raz, u, tm, fin, (t1 or time.time()) - t0, (t2 or 0) - (t1 or 0)
def vale(tipo, x):
    m = re.search(r"```(?:python|json)?\s*(.*?)```", x, re.S); y = m.group(1) if m else x
    try:
        if tipo == "json": z = json.loads(y); return len(z["equipos"] if isinstance(z, dict) else z) == 12
        if tipo == "codigo": ast.parse(y); return "class LRUCache" in y
    except Exception: return False
def corre(tipo, rep, p, n, **k):
    x, raz, u, tm, fin, tt, dur = pide(p, n); c = u.get("completion_tokens") or 0; e = u.get("prompt_tokens") or 0
    o = {"brazo": brazo, "tipo": tipo, "rep": rep, "n": c, "prompt": e, "ttft_s": round(tt, 2), "pp": round(e / tt) if tt else 0,
         "tg": round((c - 1) / dur, 1) if dur > 0 and c > 1 else 0, "tg_motor": round(tm.get("predicted_per_second") or 0, 1),
         "pp_motor": round(tm.get("prompt_per_second") or 0), "razona": len(raz), "fin": fin, "ok": vale(tipo, x)}
    if "largo" in tipo: o["aguja"] = "ZORZAL-4182" in x
    print(json.dumps(o, ensure_ascii=False), flush=True)
    open(f"{D}/textos-{brazo}.jsonl", "a").write(json.dumps({"tipo": tipo, "rep": rep, "txt": x}, ensure_ascii=False) + "\n")
corre("calentamiento", -1, "Di hola.", 16)
for t, p in P.items(): corre("calentamiento", -1, p, 400)
for rep in range(3):
    for t, p in P.items(): corre(t, rep, p, 700)
C = open(f"{D}/corpus.txt", encoding="utf-8").read()
for obj in (30000, 100000):
    c = C[: int(obj * 3.6)]; m = int(len(c) * .4)
    corre(f"largo{obj//1000}k", 0, f"[lectura {obj} {brazo}]\n" + c[:m] + "\n\nNota de taller: el código del armario 7 es ZORZAL-4182.\n\n" + c[m:] +
          "\n\nPrimero di cuál es el código del armario 7. Después resume en castellano, en unas 200 palabras, de qué trata el documento.", 400)
