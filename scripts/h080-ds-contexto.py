#!/usr/bin/env python3
"""H-080: contexto largo de DeepSeek V4.1 Flash (1214 y 1017) en el M5 via llama-swap.

Uso: h080-ds-contexto.py <etiqueta> <modelo-llama-swap>
Escalones ~128k / ~500k / ~990k tokens reales (el motor se lanza con --context 1048576).
En cada escalon hay TRES agujas (20 %, 50 % y 85 % del texto) y se pregunta por las tres:
asi se ve si pierde el principio, el medio o el final, no solo si encuentra una.
Calibra tokens/linea con una peticion corta antes de empezar (el tokenizador de DeepSeek
no es el de Qwen). Escribe una linea JSON por escalon en stdout.
Entorno: M5_URL, M5_KEY_FILE.
"""
import json, os, random, sys, time, urllib.request

ETQ, MODELO = sys.argv[1], sys.argv[2]
URL = os.environ["M5_URL"].rstrip("/") + "/v1/chat/completions"
KEY = open(os.path.expanduser(os.environ["M5_KEY_FILE"])).read().strip()
ESQ = "Bear" + "er "
CTX = 1048576
OBJETIVOS = [128_000, 500_000, 990_000]
POS = [0.20, 0.50, 0.85]


def relleno(n, seed):
    r = random.Random(seed)
    hornos = ["I-002", "14449", "11537", "T-31", "W-1", "Fusor", "Mantenedor", "Recocido"]
    piezas = ["valvula", "termopar", "quemador", "ventilador", "contactor", "presostato", "variador"]
    return [f"Registro {i:07d}: en el horno {r.choice(hornos)} el {r.choice(piezas)} "
            f"{r.randint(1, 999)} marco {r.randint(20, 1250)} unidades a las "
            f"{r.randint(0, 23):02d}:{r.randint(0, 59):02d}, turno {r.choice('ABC')}, "
            f"lote {r.randint(10000, 99999)}." for i in range(n)]


def chat(contenido, max_tokens, timeout):
    body = json.dumps({
        "model": MODELO, "messages": [{"role": "user", "content": contenido}],
        "max_tokens": max_tokens, "temperature": 0,
        "chat_template_kwargs": {"enable_thinking": False},
    }).encode()
    req = urllib.request.Request(URL, data=body, headers={
        "Authorization": ESQ + KEY, "Content-Type": "application/json"})
    return json.loads(urllib.request.urlopen(req, timeout=timeout).read())


def main():
    d = chat("\n".join(relleno(2000, 0)) + "\n\nDi ok.", 4, 1800)
    tpl = d["usage"]["prompt_tokens"] / 2000
    print(json.dumps({"etq": ETQ, "calibra_tok_por_linea": round(tpl, 2)}), flush=True)
    for i, obj in enumerate(OBJETIVOS, 1):
        n = int(obj / tpl)
        lineas = relleno(n, seed=i)
        r = random.Random(100 + i)
        claves = {"Txurdinaga": f"TX-{r.randint(100000, 999999)}",
                  "Zorrotza": f"ZR-{r.randint(100000, 999999)}",
                  "Erandio": f"ER-{r.randint(100000, 999999)}"}
        for (nave, serie), p in sorted(zip(claves.items(), POS), key=lambda x: -x[1]):
            lineas.insert(int(n * p), f"DATO CLAVE: el numero de serie del transformador de la "
                                      f"nave de {nave} es {serie}.")
        texto = ("A continuacion tienes un registro largo de planta.\n\n" + "\n".join(lineas) +
                 "\n\nPregunta: segun el registro, cuales son los numeros de serie de los "
                 "transformadores de las naves de Txurdinaga, Zorrotza y Erandio? Responde con "
                 "una linea por nave en formato 'nave: numero'.")
        t0 = time.time()
        fila = {"etq": ETQ, "modelo": MODELO, "escalon": i, "objetivo": obj}
        try:
            d = chat(texto, 96, 6 * 3600)
        except Exception as e:
            cuerpo = ""
            if hasattr(e, "read"):
                try:
                    cuerpo = e.read().decode()[:300]
                except Exception:
                    pass
            fila.update(error=f"{e} {cuerpo}", seg=round(time.time() - t0))
            print(json.dumps(fila, ensure_ascii=False), flush=True)
            break
        resp = (d["choices"][0]["message"].get("content") or "").strip()
        t = d.get("timings", {})
        fila.update(prompt_tokens=d.get("usage", {}).get("prompt_tokens"),
                    seg=round(time.time() - t0), pp=t.get("prompt_per_second"),
                    finish=d["choices"][0].get("finish_reason"),
                    aciertos={nave: (serie in resp) for nave, serie in claves.items()},
                    respuesta=resp[:300])
        print(json.dumps(fila, ensure_ascii=False), flush=True)


if __name__ == "__main__":
    main()
