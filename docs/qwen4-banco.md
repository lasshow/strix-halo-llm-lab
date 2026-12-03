# Banco de pruebas Qwen4

Estado a 03-dic-2026: **no hay pesos públicos de Qwen4 todavía.** Lo que sí hay
es soporte de la arquitectura, fusionado el mismo día:

- transformers PR #51678 «Add qwen4» (MERGE 03-dic 13:03 UTC)
- llama.cpp PR #33626 «model: qwen4» (MERGE 03-dic 18:18 UTC, 19 min de review)

Señal de lanzamiento inminente. El radar (cron `a7f6c05f841a`) vigila cada hora y
avisa solo cuando aparezca un GGUF/safetensors de tamaño real en una org fiable.

## Qué sabemos del primero

La plantilla del PR de llama.cpp se llama `Qwen4-35B-A3B.jinja`. Interpretación:
un MoE de ~35B totales con ~3B activos por token. Es deducción por el nombre del
fichero, no está confirmado por ninguna model card.

Si se confirma:
- En el M5 (128 GB) cabría entero y de sobra; la activa por token es parecida a
  la de Flash-Next, así que la generación debería ir muy rápida.
- En la 4070 Ti Super (16 GB) cabría entero con margen (un 35B IQ3/IQ4 ~ 18-20 GB
  en GGUF, o menos si hay quant agresiva).
- La incógnita es calidad: ¿un 35B-A3B iguala a Flash-Next (177B totales)? A priori
  no, pero el ratio calidad/tamaño puede merecer la pena para tareas simples.

## Pasos cuando salgan los pesos

1. Recompilar la build de llama.cpp del M5 con el PR #33626 (o usar una release
   oficial que ya lo incluya). Sin esto, `unknown architecture qwen4`.
2. Elegir quant (empezar por Q4_K_M o la GSQ/RCO equivalente de ISTA-DASLab).
3. Lanzar el A/B con `scripts/banco-qwen4.sh <repo> <gguf> <model_id> [ctx]`:
   descarga, sirve en :18090 y corre la batería de calidad y el barrido de
   contexto contra Flash-Next (producción :18080).
4. Registrar en `benchmarks/resultados.csv` y `docs/hallazgos.md` (H-07x) con
   prompt_n real, no estimado.

## No confundir

`qwen4exp` en llama.cpp es el nombre interno de la arquitectura de
**Qwen3.8-Flash-Next**, que ya corre en producción. No es Qwen4. El radar ya lo
descarta (y hay otro cron aparte, `bd81d96874ed`, para sus bugs de gfx1151).
