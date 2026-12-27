"""H-084: mide un llama-server ya arrancado (pp a ~6k, tg con salida larga, smoke funcional)."""
import argparse, json, random, time, urllib.request, base64, struct, zlib

ap = argparse.ArgumentParser()
ap.add_argument("--url"); ap.add_argument("--build"); ap.add_argument("--modelo")
a = ap.parse_args()

def post(path, body, t=900):
    rq = urllib.request.Request(a.url + path, json.dumps(body).encode(), {"Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(rq, timeout=t).read())

def png_rojo():
    w = h = 32
    raw = b"".join(b"\x00" + b"\xff\x00\x00" * w for _ in range(h))
    ch = lambda t, d: struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
    return b"\x89PNG\r\n\x1a\n" + ch(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + ch(b"IDAT", zlib.compress(raw)) + ch(b"IEND", b"")

out = {"build": a.build, "modelo": a.modelo}
try:
    if a.modelo == "embeddings":
        r = post("/v1/embeddings", {"input": ["horno de recocido", "horno de recocido continuo", "receta de paella"]})
        v = [d["embedding"] for d in r["data"]]
        cos = lambda x, y: sum(i * j for i, j in zip(x, y)) / (sum(i * i for i in x) ** .5 * sum(j * j for j in y) ** .5)
        out.update(dim=len(v[0]), sim_cercano=round(cos(v[0], v[1]), 4), sim_lejano=round(cos(v[0], v[2]), 4),
                   ok=cos(v[0], v[1]) > cos(v[0], v[2]))
        t0 = time.time()
        for _ in range(20): post("/v1/embeddings", {"input": ["texto de prueba %d sobre quemadores" % i for i in range(16)]})
        out["emb_por_s"] = round(20 * 16 / (time.time() - t0), 1)
    else:
        random.seed(7)
        pal = "quemador termopar refractario consigna rampa caudal presostato electroválvula variador contactor".split()
        largo = " ".join(random.choice(pal) for _ in range(2500 if a.modelo == "jev-2b" else 4500))
        pps, tgs = [], []
        for rep in range(3):
            r = post("/v1/chat/completions", {"messages": [{"role": "user", "content": f"[{rep}{time.time()}] {largo}\n\nCuenta en una frase cuántas veces aparece 'rampa'."}],
                                               "max_tokens": 16, "temperature": 0, "cache_prompt": False,
                                               "chat_template_kwargs": {"enable_thinking": False}})
            pps.append(r["timings"]["prompt_per_second"]); out["pp_prompt_n"] = r["timings"]["prompt_n"]
            r = post("/v1/chat/completions", {"messages": [{"role": "user", "content": f"[{rep}] Escribe en Python una clase ColaPrioridad con heap, métodos push, pop, peek y __len__, con docstrings y 5 tests unittest."}],
                                               "max_tokens": 600, "temperature": 0, "cache_prompt": False,
                                               "chat_template_kwargs": {"enable_thinking": False}})
            tgs.append(r["timings"]["predicted_per_second"]); out["tg_n"] = r["timings"]["predicted_n"]
            txt = r["choices"][0]["message"]["content"]
        out.update(pp=round(sorted(pps)[1], 1), tg=round(sorted(tgs)[1], 1), pps=[round(x) for x in pps], tgs=[round(x, 1) for x in tgs],
                   ok=("ColaPrioridad" in txt and "heap" in txt), muestra=txt[:120])
        if a.modelo == "gemma4":
            img = base64.b64encode(png_rojo()).decode()
            r = post("/v1/chat/completions", {"messages": [{"role": "user", "content": [
                {"type": "text", "text": "¿De qué color es esta imagen? Responde con una palabra."},
                {"type": "image_url", "image_url": {"url": "data:image/png;base64," + img}}]}], "max_tokens": 300, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}})
            m = r["choices"][0]["message"]; c = ((m.get("content") or "") + " " + (m.get("reasoning_content") or "")).lower()
            out["vision"] = c.strip()[:20]; out["ok"] = out["ok"] and "roj" in c
except Exception as e:
    out["error"] = str(e)[:300]
print(json.dumps(out, ensure_ascii=False), flush=True)
