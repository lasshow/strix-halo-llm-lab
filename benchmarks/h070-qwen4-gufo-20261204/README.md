# H-070 · Qwen4-35B-A3B — datos crudos

Medido 2026-12-04 en el M5 (Strix Halo). Motor Gufo 0.40.0 (release del 04-dic, soporte Qwen4 fusionado en PR #1614) y llama.cpp `59b7165`. Producción restaurada tras cada ventana (`/health` 200).

## Velocidad por familia (tg t/s, pasada caliente = rep 1)

Fuente en el M5: `resultados_gufo.jsonl` (Qwen4 en Gufo) y `resultados.jsonl` (Flash-Next en Gufo y Qwen4 en llama.cpp), bajo el directorio de GGUF de Qwen4.

| familia | Flash-Next (Gufo UD-Q4_K_XL) | Qwen4 (llama.cpp Q8_0 MTP n2) | Qwen4 (Gufo UD-Q4_K_XL MTP) |
|---|---|---|---|
| código | 69,6 | 60,9 | 96,9 |
| JSON | 81,6 | 65,6 | 106,6 |
| prosa | 41,5 | 48,7 | 72,1 |
| creativo | 38,4 | 46,8 | 65,3 |

Nota: en Gufo la pasada 0 es el calentamiento (la 1 sale de caché); los números de la tabla son la pasada 1. En llama.cpp las dos pasadas son estables.

## Barrido de contexto (Qwen4 en Gufo, aguja enterrada a la mitad)

| objetivo | prompt_n real | pp t/s | tg t/s | aguja |
|---|---|---|---|---|
| 4k | 3.036 | 3.003,2 | 93,25 | OK |
| 16k | 12.036 | 2.901,7 | 91,78 | OK |
| 32k | 24.012 | 2.863,5 | 94,14 | OK |
| 65k | 48.732 | 2.792,1 | 92,44 | OK |
| 131k | 98.172 | 2.671,9 | 91,02 | OK |
| 200k | 149.868 | 2.564,1 | 111,18 | OK |
| 262k | 196.308 | 2.475,0 | 111,07 | OK |

De 3k a 196k tokens: prefill −18 %, generación +19 %. Aguja OK en todos los puntos.

## Calidad (verificadores objetivos)

Qwen4 pasa: 3 funciones de código (asserts ejecutados), JSON válido, aritmética, dato enterrado a 30k, visión. 6/6 efectivas (la aguja con «contraseña» es rechazo de seguridad, no fallo de recuperación).

## Metadatos de arquitectura (leídos del GGUF)

| | Flash-Next | Qwen4-35B-A3B |
|---|---|---|
| arquitectura | qwen4exp | qwen4exp |
| bloques | 48 | 41 |
| expertos totales / usados | 512 / 10 | 256 / 8 |
| emb / cabezas attn / kv | 2560 / 24 / 2 | 2048 / 16 / 2 |
| FFN experto (gate+up+down) | 2560×640×3 = 4,92 M | 2048×512×3 = 3,15 M |
| contexto declarado | 262.144 | 1.048.576 |
