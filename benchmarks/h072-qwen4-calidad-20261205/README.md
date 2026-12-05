# H-072 — Calidad Qwen4-35B-A3B vs Flash-Next (2026-12-05)

Una pasada por brazo, `enable_thinking:false`, misma batería privada de 27 prompts (`scripts/bench-calidad.py`)
+ verificación de código (`scripts/verifica-codigo.py`) + batería multisalto del RAG privado (35 preguntas).

| | Flash-Next (Gufo 0.40.0) | Qwen4 Q4 (Gufo 0.40.0) | Qwen4 Q8 (llama.cpp) |
|---|---|---|---|
| Código: pasa las pruebas | 4/4 | **2/4** (Rust duración ISO, Python top-n: orden) | 4/4 |
| Lógica R3 (respuesta «sí») | OK | **MAL** («no se puede saber») | «sí» con justificación contradictoria |
| Corrección ortográfica E1 | OK | **cambia el sentido** | **cambia el sentido** |
| K2 (qué limita un MoE) | ancho de banda | confuso (cómputo + bus) | confuso |
| Recuento de palabras I1/I3 | falla | falla | falla |
| Resto (cálculo, JSON, idiomas, correo, chino) | OK | OK | OK |
| RAG multisalto | 35/35 | 35/35 | no medido |
| tg / pp mediana (t/s) | 56,6 / 357 | 87,5 / 787 | 43,1 / 258 |

Corrección manual de las respuestas no-código hecha por el agente leyendo las tres salidas (las respuestas
se quedan en `private/` porque los prompts son privados).

Lectura: el Q8 recupera los dos fallos de código del Q4 → buena parte de la pérdida es de cuantización, pero
el Q8 solo corre en llama.cpp y ahí va más lento que Flash-Next. Límite: n=1 por prompt.
