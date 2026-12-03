#!/usr/bin/env python3
"""H-069: cache de contexto de Gufo (RAM y disco) con conversaciones multi-turno.

Simula el uso real de Hermes: varias conversaciones largas (prompt de sistema de
decenas de miles de tokens) que se turnan sobre 2 sesiones de Gufo. Cada vuelta a
una conversacion cae en una sesion que acaba de servir a otra, asi que su estado
solo puede salir de un checkpoint (RAM o disco) o de rehacer el prefill.

Fases:
  rondas    -> N rondas A,B,C,... (cada turno = 1 pregunta corta, respuesta corta)
  reinicio  -> 1 turno mas por conversacion, pensado para lanzarse tras reiniciar
               el servidor (mide si el disco sobrevive al reinicio)

Mide por peticion lo que reporta Gufo en usage.gufo: ttft_ms, reuse
(none/live/ram/disk), cached_tokens, prefill_tokens, cache_miss_reason. Sin
dependencias: solo stdlib. Escribe una fila JSONL por peticion.

Uso:
  h069-cache-multiturno.py --corpus hallazgos.md --brazo A --fase rondas \
      --estado estado.json --salida h069.jsonl
"""
import argparse
import json
import os
import time
import urllib.request

PREGUNTAS = [
    "Resume en una frase el primer hallazgo que aparece en el documento.",
    "Cual es la cifra numerica mas alta que aparece en el documento? Solo el numero.",
    "Nombra un modelo de lenguaje que se mencione en el documento.",
    "En una frase: que se midio en el ultimo hallazgo del documento?",
    "Que palabra se repite mas en los titulos del documento? Solo la palabra.",
    "Di una fecha que aparezca en el documento.",
]


def meminfo_disponible_mib():
    try:
        with open("/proc/meminfo") as f:
            for linea in f:
                if linea.startswith("MemAvailable:"):
                    return int(linea.split()[1]) // 1024
    except OSError:
        pass
    return None


def pide(url, mensajes, max_tokens, timeout):
    cuerpo = {
        "model": "qwen3.8-flash-next",
        "messages": mensajes,
        "max_tokens": max_tokens,
        "temperature": 0,
        "chat_template_kwargs": {"enable_thinking": False},
    }
    req = urllib.request.Request(
        url, data=json.dumps(cuerpo).encode(), headers={"Content-Type": "application/json"}
    )
    t0 = time.monotonic()
    with urllib.request.urlopen(req, timeout=timeout) as r:
        d = json.load(r)
    pared = time.monotonic() - t0
    return d, pared


def sistemas(corpus, n_conv, chars):
    texto = open(corpus, encoding="utf-8").read()
    if len(texto) < n_conv * chars:
        raise SystemExit("corpus corto: %d chars, hacen falta %d" % (len(texto), n_conv * chars))
    out = []
    for i in range(n_conv):
        trozo = texto[i * chars:(i + 1) * chars]
        out.append(
            "Eres un asistente tecnico. Responde siempre en castellano y muy breve. "
            "Documento de referencia %d:\n\n%s" % (i + 1, trozo)
        )
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:18080/v1/chat/completions")
    ap.add_argument("--corpus", required=True)
    ap.add_argument("--brazo", required=True)
    ap.add_argument("--fase", choices=["rondas", "reinicio"], required=True)
    ap.add_argument("--estado", required=True, help="JSON con el historial de cada conversacion")
    ap.add_argument("--salida", required=True)
    ap.add_argument("--conversaciones", type=int, default=4)
    ap.add_argument("--chars", type=int, default=150000, help="chars de corpus por conversacion")
    ap.add_argument("--rondas", type=int, default=4)
    ap.add_argument("--max-tokens", type=int, default=48)
    ap.add_argument("--timeout", type=int, default=900)
    a = ap.parse_args()

    if a.fase == "rondas":
        historial = [[{"role": "system", "content": s}] for s in sistemas(a.corpus, a.conversaciones, a.chars)]
        rondas = a.rondas
        turno0 = 0
    else:
        with open(a.estado) as f:
            est = json.load(f)
        historial = est["historial"]
        rondas = 1
        turno0 = est["turnos"]

    nombres = [chr(ord("A") + i) for i in range(len(historial))]
    with open(a.salida, "a") as fs:
        for r in range(rondas):
            for i, msgs in enumerate(historial):
                turno = turno0 + r
                msgs.append({"role": "user", "content": PREGUNTAS[turno % len(PREGUNTAS)]})
                try:
                    d, pared = pide(a.url, msgs, a.max_tokens, a.timeout)
                except Exception as e:  # noqa: BLE001 - se registra y se sigue
                    fila = {"brazo": a.brazo, "fase": a.fase, "conv": nombres[i], "turno": turno, "error": str(e)}
                    fs.write(json.dumps(fila) + "\n")
                    fs.flush()
                    print("[ERROR] %s %s t%d %s" % (a.brazo, nombres[i], turno, e), flush=True)
                    msgs.pop()
                    continue
                u = d.get("usage", {})
                g = u.get("gufo", {})
                cc = g.get("component_cache", {})
                texto = d["choices"][0]["message"].get("content") or ""
                msgs.append({"role": "assistant", "content": texto})
                fila = {
                    "brazo": a.brazo,
                    "fase": a.fase,
                    "conv": nombres[i],
                    "turno": turno,
                    "prompt_tokens": u.get("prompt_tokens"),
                    "cached_tokens": u.get("cached_tokens"),
                    "prefill_tokens": g.get("prefill_tokens"),
                    "reuse": cc.get("reuse"),
                    "miss": g.get("cache_miss_reason"),
                    "ttft_ms": g.get("ttft_ms"),
                    "prefill_ms": g.get("prefill_ms"),
                    "restore_ms": g.get("cache_restore_ms"),
                    "restored_bytes": cc.get("restored_bytes"),
                    "ram_ledger_bytes": cc.get("global_ram_bytes"),
                    "pared_s": round(pared, 3),
                    "finish": d["choices"][0].get("finish_reason"),
                    "host_disponible_mib": meminfo_disponible_mib(),
                    "ts": time.time(),
                }
                fs.write(json.dumps(fila) + "\n")
                fs.flush()
                print(
                    "[%s/%s] %s t%d prompt=%s cache=%s prefill=%s reuse=%s ttft=%.0fms pared=%.1fs"
                    % (
                        a.brazo, a.fase, nombres[i], turno, fila["prompt_tokens"], fila["cached_tokens"],
                        fila["prefill_tokens"], fila["reuse"], fila["ttft_ms"] or -1, pared,
                    ),
                    flush=True,
                )

    with open(a.estado, "w") as f:
        json.dump({"historial": historial, "turnos": turno0 + rondas}, f)


if __name__ == "__main__":
    main()
