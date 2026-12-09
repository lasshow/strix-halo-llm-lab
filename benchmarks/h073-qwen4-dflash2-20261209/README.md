# H-073 — Qwen4-35B-A3B con DFlash2 en Gufo 0.41.0 (2026-12-09)

Imagen oficial `gufo-runtime@sha256:d7dd91fb…` (0.41.0). Tres brazos en el mismo contenedor de prueba
(loopback :18091, sin clave), producción parada durante la ventana y restaurada al final:

- `mtp_viejo`: pesos UD-Q4_K_XL que había desde H-070 + `--speculative mtp`.
- `mtp_nuevo`: pesos UD-Q4_K_XL republicados con 0.41.0 (SHA verificado contra `models.lock.json`) + MTP.
- `dflash2`: pesos nuevos + `--speculative dflash2 --dflash-model Qwen4-35B-A3B-DFlash2-Q4_K_M.gguf` (2,0 GB).

Velocidad (`scripts/h073-bench-dflash2.py` dentro de `scripts/h073-ventana-dflash2.sh`): 384 tokens, greedy,
sin razonar, 2 repeticiones, decode t/s del cliente. La SHA de cada respuesta es **idéntica en los tres
brazos**: el drafter no cambia la salida, solo la velocidad.

| prueba | mtp_viejo | mtp_nuevo | dflash2 | dflash2 vs viejo |
|---|---|---|---|---|
| código | 105,6 | 121,6 | **140,4** | +33 % |
| JSON | 95,0 | 114,9 | **128,9** | +36 % |
| SQL | 105,2 | 118,7 | **135,8** | +29 % |
| prosa | 76,6 | 67,1 | **83,2** | +9 % |
| creativo | 74,3 | 62,8 | 73,7 | −1 % (ruido) |
| 2 usuarios (agregado) | 109,6 | 106,3 | **122,6** | +12 % |
| resumen 40.333 tok (decode) | 93,0 | **107,4** | 93,7 | +1 % |
| resumen 40.333 tok (prefill, log servidor) | 2.919 | 2.936 | 3.056 | +5 % |

Aceptación del borrador (log del servidor, `acceptance_pct`): en el documento largo MTP nuevo 61 %, DFlash2 69 %,
pero MTP propone más tokens por ronda y gana en t/s. Coincide con la nota del autor: respuestas cortas → DFlash2;
documentos de 30k+ → MTP ~15 % mejor.

Calidad (`scripts/h073-qwen4-dflash2-calidad.sh`, misma batería privada de 27 prompts que H-072, una pasada):

| | Qwen4 Q4 0.40.0 MTP (H-072) | Qwen4 Q4 0.41.0 DFlash2 |
|---|---|---|
| Código: pasa las pruebas | 2/4 | 3/4 (C1 Rust ya pasa; C5 Python sigue fallando) |
| Lógica R3 | MAL | MAL (empieza «sí» y acaba «no se puede saber») |
| E1 ortografía | cambia el sentido | idéntica (sigue cambiando el sentido) |
| tg / pp mediana (t/s) | 87,5 / 787 | **111,5 / 860** |

Lectura: +27 % de generación en la batería de calidad con la misma calidad (el +1 en código es una sola pasada:
no se atribuye a DFlash2, que por construcción no altera la salida; cambian también los pesos). Los fallos de
calidad de H-072 siguen ahí → Qwen4 continúa a demanda, Flash-Next en producción.

Ficheros: `velocidad.jsonl` (con textos), `ventana-servidor.txt` (log de la ventana con las líneas de Gufo),
`bateria-*.txt`, `verif-*.{txt,json}`, `runner.txt`, `speculative.txt`. Las respuestas de la batería quedan en
`private/` (prompts privados).
