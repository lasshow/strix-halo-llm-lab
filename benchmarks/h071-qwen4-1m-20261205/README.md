# H-071 — Qwen4-35B-A3B lee de verdad 1M de tokens en el M5 (2026-12-05)

Motor: Gufo 0.40.0 (digest `sha256:5879bce8…`), unidad `llama-qwen4`, `--context 1048576 --sessions 2 --speculative mtp`,
caché de KV en RAM 16 GiB + disco 32 GiB. Petición por llama-swap (:8080, modelo `qwen4-35b-a3b`), `enable_thinking:false`,
`temperature 0`, `max_tokens 64`.

Prueba: registro de planta sintético (líneas pseudoaleatorias, semilla fija por escalón) con UNA aguja a mitad del texto
(un nº de serie inventado `TX-xxxxxx`); pregunta al final. Tokens = `usage.prompt_tokens` devueltos por el servidor (no estimados).

| Escalón | Tokens reales | Tiempo total | Lectura (pp) | finish | Aguja |
|---|---:|---:|---:|---|---|
| 1 | 127.965 | 1,4 min | 2.600 t/s | stop | encontrada |
| 2 | 500.145 | 4,1 min | 2.038 t/s | stop | encontrada |
| 3 | 990.202 | 10,3 min | 1.601 t/s | stop | encontrada |

Salida literal en `resultados.txt`; script en `scripts/h071-qwen4-1m.py`.

Límites (no vender como más de lo que es):
- Una sola aguja, en mitad del texto, con relleno muy repetitivo: prueba recuperación, NO razonamiento sobre 1M.
- Una pasada por escalón (sin repetición), caché fría.
- Sin medir memoria pico ni velocidad de generación a 1M (solo 64 tokens de salida).
