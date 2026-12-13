#!/usr/bin/env python3
"""Prueba de contexto largo de Qwen4-35B-A3B en el M5 (via llama-swap :8080).

Tres escalones (~128k, ~500k, ~990k tokens reales), aguja a mitad del texto.
Resultados linea a linea en /var/lib/qwen4-1m/resultados.txt (el A8 los reenvia a Telegram).
Al acabar (o fallar) devuelve produccion a Flash-Next y quita el centinela.
"""
import json, os, random, threading, time, urllib.request

OUT_DIR = os.environ.get("QWEN4_1M_DIR", "/var/lib/qwen4-1m")
RES = OUT_DIR + "/resultados.txt"
URL = "http://127.0.0.1:8080/v1/chat/completions"
MODELO = os.environ.get("QWEN4_1M_MODELO", "qwen4-35b-a3b")  # H-074: tambien qwen4-35b-a3b-f16
CENTINELA = "/etc/llama-guard.disable"
CTX = 1048576
OBJETIVOS = [128_000, 500_000, 990_000]

os.makedirs(OUT_DIR, exist_ok=True)
KEY = [l.split("=", 1)[1].strip().strip('"') for l in open("/etc/llama-server/llama-swap.env")
       if l.startswith("M5_KEY_QWEN=")][0]
fin = threading.Event()


def res(msg):
    linea = time.strftime("%H:%M ") + msg
    print(linea, flush=True)
    with open(RES, "a") as f:
        f.write(linea + "\n")


def refresca_centinela():
    # el autorrescate excusa el centinela solo 2 h: se renueva cada 20 min mientras dure la prueba
    while not fin.is_set():
        open(CENTINELA, "a").close()
        os.utime(CENTINELA, None)
        fin.wait(1200)


def relleno(n_lineas, seed):
    r = random.Random(seed)
    hornos = ["I-002", "14449", "11537", "T-31", "W-1", "Fusor", "Mantenedor", "Recocido"]
    piezas = ["valvula", "termopar", "quemador", "ventilador", "contactor", "presostato", "variador"]
    out = []
    for i in range(n_lineas):
        out.append(f"Registro {i:07d}: en el horno {r.choice(hornos)} el {r.choice(piezas)} "
                   f"{r.randint(1, 999)} marco {r.randint(20, 1250)} unidades a las "
                   f"{r.randint(0, 23):02d}:{r.randint(0, 59):02d}, turno {r.choice('ABC')}, "
                   f"lote {r.randint(10000, 99999)}.")
    return out


def chat(contenido, timeout):
    body = json.dumps({
        "model": MODELO,
        "messages": [{"role": "user", "content": contenido}],
        "max_tokens": 64, "temperature": 0,
        "chat_template_kwargs": {"enable_thinking": False},
    }).encode()
    req = urllib.request.Request(URL, data=body, headers={
        "Authorization": "Bearer " + KEY, "Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=timeout).read())


def main():
    open(RES, "w").close()
    threading.Thread(target=refresca_centinela, daemon=True).start()
    res("INICIO prueba 1M de Qwen4 (escalones 128k / 500k / 990k)")
    tok_por_linea = 51.4  # medido con /tokenize de Flash-Next (misma familia); se recalibra con prompt_tokens real
    try:
        for i, objetivo in enumerate(OBJETIVOS, 1):
            n = int(objetivo / tok_por_linea)
            lineas = relleno(n, seed=i)
            serie = f"TX-{random.Random(100 + i).randint(100000, 999999)}"
            lineas.insert(n // 2, f"DATO CLAVE: el numero de serie del transformador de la nave "
                                  f"de Txurdinaga es {serie}.")
            texto = ("A continuacion tienes un registro largo de planta.\n\n" + "\n".join(lineas) +
                     "\n\nPregunta: segun el registro, cual es el numero de serie del transformador "
                     "de la nave de Txurdinaga? Responde solo con el numero de serie.")
            t0 = time.time()
            try:
                d = chat(texto, timeout=5 * 3600)
            except Exception as e:
                cuerpo = ""
                if hasattr(e, "read"):
                    try:
                        cuerpo = e.read().decode()[:300]
                    except Exception:
                        pass
                res(f"ESCALON {i} FALLA tras {time.time() - t0:.0f} s: {e} {cuerpo}")
                break
            dt = time.time() - t0
            u = d.get("usage", {})
            pt = u.get("prompt_tokens", 0)
            resp = (d["choices"][0]["message"].get("content") or "").strip()
            fr = d["choices"][0].get("finish_reason")
            t = d.get("timings", {})
            pp = t.get("prompt_per_second")
            ok = serie in resp
            res(f"ESCALON {i}: {pt:,} tokens reales, {dt / 60:.1f} min"
                + (f" ({pp:.0f} t/s de lectura)" if pp else "")
                + f", finish={fr}, aguja {'ENCONTRADA' if ok else 'NO encontrada'}"
                + f" -> respuesta: {resp[:80]!r} (esperado {serie})")
            if pt:
                tok_por_linea = pt / (n + 3)
            if pt and pt + 64 > CTX:
                break
    finally:
        fin.set()
        res("Devolviendo produccion a Flash-Next...")
        try:
            body = json.dumps({"model": "qwen3.8-flash-next", "messages": [
                {"role": "user", "content": "di ok"}], "max_tokens": 8,
                "chat_template_kwargs": {"enable_thinking": False}}).encode()
            req = urllib.request.Request(URL, data=body, headers={
                "Authorization": "Bearer " + KEY, "Content-Type": "application/json"})
            d = json.loads(urllib.request.urlopen(req, timeout=900).read())
            res("Flash-Next de vuelta: " + str(d["choices"][0].get("finish_reason")))
        except Exception as e:
            res(f"OJO: Flash-Next no ha vuelto solo ({e}); el autorrescate lo levantara")
        try:
            os.remove(CENTINELA)
        except FileNotFoundError:
            pass
        res("FIN")


if __name__ == "__main__":
    main()
