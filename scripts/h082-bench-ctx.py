#!/usr/bin/env python3
"""Barrido de contexto realista (26-dic-2026).

Para cada profundidad manda un prompt de texto REAL y variado (código Python de la
stdlib, sin repeticiones), con un nonce delante para que ninguna caché (RAM/disco de
Gufo) reutilice nada, una aguja a mitad y una tarea que obliga a generar ~250 tokens.
Mide prefill (prompt_per_second) y generación A ESA PROFUNDIDAD (predicted_per_second),
comprueba la aguja y anota la RAM libre del M5. Una línea JSONL por petición.

Uso: bench_ctx.py --url URL --modelo M --brazo ETIQ --prof 1000 32000 ... --salida f.jsonl
     (clave en la variable LLAMA_KEY; vacía = sin cabecera)
"""
import argparse, glob, json, os, random, subprocess, time, urllib.error, urllib.request

ESQ = "Bear" + "er"
CORPUS = sorted(glob.glob("/usr/lib64/python3*/**/*.py", recursive=True))


def texto(n_chars, semilla):
    rnd = random.Random(semilla)
    fs = CORPUS[:]
    rnd.shuffle(fs)
    trozos, total = [], 0
    for f in fs:
        try:
            t = open(f, errors="ignore").read()
        except OSError:
            continue
        if len(t) < 2000:
            continue
        trozos.append(f"\n# ==== {os.path.basename(f)} ====\n{t}")
        total += len(trozos[-1])
        if total >= n_chars:
            break
    return "".join(trozos)[:n_chars]


def ram_libre_gib():
    for ln in open("/proc/meminfo"):
        if ln.startswith("MemAvailable"):
            return round(int(ln.split()[1]) / 2**20, 1)


def pide(a, prof, ratio, intento):
    clave = f"{random.randint(100000, 999999)}-{random.choice('KLMNPRSTVX')}"
    cuerpo = texto(int(prof * ratio), semilla=prof * 7 + intento)
    mitad = len(cuerpo) // 2
    aguja = f"\n# NOTA DE ALMACEN: el numero de lote de los ladrillos refractarios del horno 7 es {clave}.\n"
    nonce = f"[sesion {time.time_ns()}]\n"
    prompt = nonce + cuerpo[:mitad] + aguja + cuerpo[mitad:]
    pregunta = ("Dentro del texto anterior hay una nota de almacén con el número de lote de los ladrillos "
                "refractarios del horno 7. Primero escribe ese número de lote exacto. Después explica en castellano, en unas "
                "200 palabras, qué hacen los dos primeros módulos de Python que aparecen.")
    body = {"model": a.modelo, "max_tokens": a.max_tokens, "temperature": 0, "cache_prompt": False,
            "messages": [{"role": "user", "content": prompt + "\n\n" + pregunta}],
            "chat_template_kwargs": {"enable_thinking": False, "thinking": False}}
    h = {"Content-Type": "application/json"}
    if os.environ.get("LLAMA_KEY"):
        h["Authorization"] = f"{ESQ} {os.environ['LLAMA_KEY']}"
    req = urllib.request.Request(a.url.rstrip("/") + "/v1/chat/completions",
                                 data=json.dumps(body).encode(), headers=h)
    t0 = time.time()
    reg = {"brazo": a.brazo, "modelo": a.modelo, "objetivo": prof, "intento": intento,
           "chars": len(prompt)}
    try:
        d = json.load(urllib.request.urlopen(req, timeout=a.timeout))
    except urllib.error.HTTPError as e:
        reg.update(error=f"HTTP {e.code}: {e.read()[:300]!r}")
        return reg
    except Exception as e:  # noqa: BLE001
        reg.update(error=f"{type(e).__name__}: {e}")
        return reg
    pared = time.time() - t0
    tm = d.get("timings") or {}
    msg = d["choices"][0]["message"]
    txt = (msg.get("content") or "") + (msg.get("reasoning_content") or "")
    us = d.get("usage") or {}
    reg.update(pared_s=round(pared, 1), prompt_n=tm.get("prompt_n") or us.get("prompt_tokens"),
               pp=tm.get("prompt_per_second"), tg=tm.get("predicted_per_second"),
               gen_n=tm.get("predicted_n") or us.get("completion_tokens"),
               aguja=clave in txt, fin=d["choices"][0].get("finish_reason"),
               ram_libre_gib=ram_libre_gib(), texto=txt[:300])
    if reg["pp"] is None and reg["prompt_n"]:
        reg["sin_timings"] = True
    return reg


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", required=True)
    ap.add_argument("--modelo", required=True)
    ap.add_argument("--brazo", required=True)
    ap.add_argument("--prof", nargs="+", type=int, required=True)
    ap.add_argument("--salida", required=True)
    ap.add_argument("--max-tokens", type=int, default=320)
    ap.add_argument("--timeout", type=int, default=2400)
    ap.add_argument("--reps-cortas", type=int, default=2, help="repeticiones hasta 32k")
    a = ap.parse_args()
    ratio = 3.2  # chars por token estimado; se recalibra con prompt_n real
    with open(a.salida, "a") as out:
        # calentamiento (carga del modelo), no cuenta
        r = pide(a, 2000, ratio, 0)
        r["fase"] = "calentamiento"
        out.write(json.dumps(r, ensure_ascii=False) + "\n"); out.flush()
        if r.get("prompt_n"):
            ratio = r["chars"] / r["prompt_n"]
        for prof in a.prof:
            reps = a.reps_cortas if prof <= 32000 else 1
            for i in range(1, reps + 1):
                r = pide(a, prof, ratio, i)
                r["fase"] = "medida"
                out.write(json.dumps(r, ensure_ascii=False) + "\n"); out.flush()
                print(json.dumps({k: r.get(k) for k in ("brazo", "objetivo", "prompt_n", "pp", "tg",
                                                         "aguja", "ram_libre_gib", "error")}),
                      flush=True)
                if r.get("error"):
                    return  # más profundo fallará igual: siguiente modelo
                if r.get("prompt_n"):
                    ratio = r["chars"] / r["prompt_n"]


if __name__ == "__main__":
    main()
