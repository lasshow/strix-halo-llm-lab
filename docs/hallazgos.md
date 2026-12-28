# Bitácora de hallazgos

Orden cronológico inverso. Incluye las conclusiones que resultaron ser **falsas**: dejarlas escritas evita repetir el error.

---

## H-087 · Sobremesa 4070 Ti Super: Strata 0.1.96 supera a llama.cpp con Qwen4 (+50-60 % decode, 3× lectura larga); NemoChonk Nano 95B-A7B Compact no compensa (2026-12-27/28)

**Estado: medido. Strata sustituye a llama.cpp en el sobremesa; NemoChonk descartado y borrado.** Datos en `benchmarks/h087-strata-pc-20261228/` (`strata-vs-llama/` y `nemochonk/`).

- Equipo: el de H-081 (Ryzen 7 7800X3D, 32 GB DDR5-5200, RTX 4070 Ti Super 16 GB, Windows 11). Contexto 131072, temperatura 0, sin razonamiento, cronómetro externo por streaming (`banco2.py`, mismos prompts que H-081).
- Qwen4-35B-A3B UD-IQ4_XS, dos rondas alternas llama.cpp b13729 (`--moe-cache-fit`, KV q8, MTP n2, `--cache-ram 512 -ctxcp 2`) / Strata 0.1.96 (MTP), decode t/s código / prosa / JSON: **124 / 103 / 138 frente a 190 / 164 / 209**.
- Primer token con 31.454 tokens: 35,1 s frente a 6,0 s; con 106.396: 76,0 s frente a 23,1 s. Ojo: esa mañana llama.cpp leyó 100k a 2.767 t/s y en el A/B a ~1.400 con la RAM casi agotada; la ventaja en lectura puede estar inflada.
- RAM libre mínima: 32-282 MB (llama.cpp) frente a 7,5-7,7 GB (Strata).
- Calidad, 12 intentos a temp 0,7 de C1/C4/C5/C6 con verificador: Strata 39/48 (7/12/10/10), llama.cpp 34/48 (5/12/6/11). Sin pérdida visible; la diferencia a favor no es concluyente. Una sola pasada a temp 0 había dado 2 frente a 3 aciertos: un fallo aislado no prueba pérdida de calidad.
- NemoChonk-Nano-95B-A7B Compact (Strata, pack oficial 2,92 bpw expertos + DMTP5, esfuerzo `low`, 0 caracteres de razonamiento): Strata reparte 13,8 GiB en gráfica, 19,5 GiB en RAM y 6,1 GiB leídos del SSD.
  - Decode 20 / 34 / 41 t/s (código / prosa / JSON), 5-9× más lento que Qwen4 en Strata.
  - Primer token con 29.693 tokens: 13,5 s; con 100.787: 117,6 s (Qwen4: 6,0 y 23,1 s). Aguja encontrada en ambos.
  - RAM libre mínima 510 MB.
  - Calidad, mismos 12 intentos: **36/48** (7/10/9/10) frente a 39/48 de Qwen4.
- Límites: la calidad de NemoChonk se compara con los datos de Qwen4 del día anterior en la misma máquina, no en rondas alternas. En la batería de NemoChonk, `bench-calidad.py` lleva además `reasoning_effort` por la variable `ESFUERZO` (copia local, no cambia el script del repo).

---

## H-084 · llama.cpp oficial v1.2.0 sustituye a la build 81ef10ea+parche (28-sep) en los modelos de llama-swap: +64 % prefill en Qwen3-8B, +28 % embeddings, tg igual (2026-12-27)

**Estado: PROMOVIDA a producción** (`/models/llama-current` → build `7b923e60`, tag v1.2.0). Vuelta atrás: `builds.sh volver`. Datos en `benchmarks/h084-llamacpp-v120-20261227/`, scripts `scripts/h084*.{sh,py}`.

- Alcance: solo lo que lanza llama-swap con `llama-current` (Gemma 4 26B-A4B con MTP y visión, Qwen3-8B, Jev 2B, embeddings). Qwen4, Flash-Next y DeepSeek van con Gufo: no les afecta.
- Método: misma ventana, llama-swap parado, los dos binarios sobre los mismos GGUF y flags de producción; pp con prompt sin caché (~6-12k), tg con 600 tokens de código, mediana de 3; smoke funcional (código con `ColaPrioridad`, visión «rojo» en Gemma, similitud coseno ordenada en embeddings). Promoción automática solo si nada baja de 97 % y todo pasa.

| modelo | pp vieja → nueva | tg vieja → nueva | smoke |
|---|---|---|---|
| Gemma 4 26B-A4B (MTP) | 1.395 → 1.478 (+6,0 %) | 68,0 → 67,5 (−0,7 %) | OK (visión «rojo») |
| Qwen3-8B Q4_K_M | 548 → 899 (+63,9 %) | 44,8 → 44,7 | OK |
| Jev 2B Q8_0 | 4.430 → 5.147 (+16,2 %) | 96,0 → 95,9 | OK |
| Embeddings 0.6B | 366 → 470 emb/s (+28,4 %) | — | OK |

- Primera pasada descartada por fallo PROPIO del banco (falló igual en las dos builds): prompt de 11,7k tokens para Jev (ctx 8192) y visión con `max_tokens: 10`, en que Gemma razonaba y devolvía `content` vacío.
- Comprobado tras promover: embeddings a través de llama-swap responde y el proceso corre desde la build nueva.

---

## H-083 · Repetición de H-077 con Gufo 0.45: Qwen4 Q4 empata en el RAG 14449 (35/35) y escribe un 69-95 % más rápido; sigue fallando 1 prueba de código (2026-12-27)

**Estado: medido; decisión de modelo por defecto pendiente del usuario.** Datos en `benchmarks/h083-flashnext-vs-qwen4-20261227/`, script `scripts/h083-flashnext-vs-qwen4.sh` (= H-077 con otras etiquetas).

| | Flash-Next | Qwen4 Q4 |
|---|---|---|
| código (8 casos) | pasan 4, compilan sin pruebas 2, fallan 0 | pasan 3, compilan sin pruebas 2, **falla 1 (C5, Python)** |
| RAG 14449 multisalto | 35/35, mediana 7 s | **35/35**, mediana 7 s |
| tg código / prosa / JSON (t/s) | 97,8 / 55,7 / 93,9 | 165,1 / 100,2 / 183,6 |

- Frente a H-077 (Gufo 0.42): Qwen4 pasa de 34/35 a 35/35 en el RAG; el fallo de código C5 se repite. N1/N2 (zig, go) sin verificador en el sandbox.
- Velocidad: tg de Flash-Next 92→98 y de Qwen4 144→165 en código respecto a H-077.

---

## Arreglo de montaje · `m5-swap-modelo`: añadir/quitar modelos de llama-swap con prueba previa y vuelta atrás (2026-12-27)

- Causa real del `404 no router for requested model` de H-082: `/models/llama-swap/config.yaml` es de root y el script de la campaña (usuario normal) no podía escribirla; fallaba en silencio y llama-swap nunca vio la entrada. La explicación anterior (precarga) era falsa.
- `scripts/m5-swap-modelo` (instalado en `/usr/local/bin`): copia de seguridad, edición que conserva comentarios, verificación de que solo cambia ese modelo, instancia de prueba en loopback sin hooks ni claves, reinicio y comprobación en `/v1/models`; si falla, restaura. `SOLO_PRUEBA=1` no toca producción. Probado: acepta un modelo válido, rechaza uno sin `cmd` y uno que excede la capacidad del pool (`usage (500) exceeds total (118)`).

---

## H-082 · Barrido de contexto real (1k → 526k tokens) en los modelos del M5: Qwen4 lee el doble de rápido que Flash-Next y aguanta el doble; Hy4.1-flash IQ2_M no compensa (2026-12-26)

**Estado: medido; sin cambios en producción.** Datos en `benchmarks/h082-contexto-20261226/`, script `scripts/h082-bench-ctx.py`.

- Método: por profundidad, un prompt de código real y variado (stdlib de Python barajada, sin repeticiones) con nonce delante y `cache_prompt: false` (ninguna caché RAM/disco reutiliza nada), una aguja a mitad (nº de lote inventado) y una tarea que fuerza ~250 tokens de salida. Se mide prefill (pp) y generación a esa profundidad (tg) con los `timings` del servidor, la aguja y la RAM libre del host. Hasta 32k, dos repeticiones; más allá, una. Temperatura 0, sin razonamiento.
- Primer intento de aguja descartado: con un «código de autorización» Flash-Next se negó a darlo por «información sensible» (rechazo, no fallo de memoria). Se cambió a un número de lote.

| modelo (motor) | prof. máx. probada | pp corto → largo (t/s) | tg corto → largo (t/s) | prefill a ~130k | aguja | RAM libre |
|---|---|---|---|---|---|---|
| Qwen4-35B-A3B Q4 (Gufo) | 525.889 | 2.800 → 3.400 (64k) → 2.919 (526k) | 90-100 → 53-56 (133-234k) → 88 (526k) | 47 s | 10/10 | 63-74 GiB |
| Flash-Next (Gufo, MTP) | 234.508 | 1.100 → 1.700 → 1.643 | 47-52 → 42-48 | 85 s | 9/9 | ~19 GiB |
| DeepSeek 1214 IQ1_M (llama.cpp) | 236.789 | 400 → 1.067 → 1.036 | 19,7 → 18,6 | 141 s | 9/9 | **2,4 GiB** |
| Gemma 4 26B-A4B Q8_0 (llama.cpp) | 119.719 | 1.100 → 1.327 (8k) → 453 | 49 → 28 | 277 s (120k) | 8/8 | ~78-84 GiB |
| Hy4.1-flash IQ2_M bartowski (llama.cpp 9835ebd) | 132.899 | 315 → 201 (64k) → 163 | 24 → 13 (64k) → 8,8 | 852 s | 8/8 | 15-20 GiB |

- Qwen4: el prefill apenas cae con la profundidad (3.400 → 2.900 de 8k a 526k). Las caídas de tg a 133k-234k (53-56) y la recuperación a 88 en 526k no encajan con una degradación monótona: tratarlas como dispersión de una sola repetición hasta repetirlas.
- Qwen4 frente a H-077 (13-dic): pp 857 entonces frente a ~3.400 hoy. Cambian la versión de Gufo y el prompt. Causa **no verificada**.
- DeepSeek 1214 deja el host con 2,4 GiB libres a 237k: margen de OOM nulo para ir más profundo.
- Gemma 4: único modelo cuyo prefill se hunde con la profundidad (×0,34 de 8k a 120k); útil solo en contextos cortos.
- Hy4.1-flash: 92 GB cargado con ctx 262144 (20 GiB libres). A 250k el servidor falla con `Compute error` (`ggml_backend_sched_graph_compute_async failed with error -1`) en Vulkan. ~10× más lento que Qwen4 en prefill y en tg a profundidad. **Descartado y borrado del M5.**
- Fallo propio del montaje: la entrada `hy41-flash` añadida a la config de llama-swap (v269, router capacity) devolvía siempre `404 no router for requested model`. Se atribuyó primero a la precarga de Flash-Next tras el restart, pero el reintento esperando a `ready` falló igual → esa explicación era **falsa**; causa real sin investigar. Se midió arrancando `llama-server` a mano con llama-swap parado y temporizador de hombre muerto.

---

## H-081 · Qwen4-35B-A3B en una gráfica de 16 GB: la caché de expertos de llama.cpp iguala al M5 en velocidad (2026-12-25)

**Estado: medido (3 repeticiones de velocidad, 1 pasada de calidad, 1 lectura larga por brazo). Uso a demanda en el sobremesa; el M5 no cambia.**

- Equipo: Ryzen 7 7800X3D, 32 GB DDR5-5200, RTX 4070 Ti Super 16 GB, Windows 11. llama.cpp b13712 CUDA, `--moe-cache-fit`, contexto 131072, greedy, sin razonamiento. Mismos prompts que H-077.
- Decode t/s, mediana (código / prosa / JSON):
  - UD-IQ4_XS, KV q8, MTP n2: **131 / 111 / 144**; sin MTP 96 / 97 / 99; KV 16 bits + MTP 118 / 109 / 142.
  - UD-Q4_K_XL, KV q8, MTP n2: 103 / 92 / 123; sin MTP 87 / 92 / 94.
  - Referencia M5 (H-077, Gufo + DFlash2, UD-Q4_K_XL): 144 / 90 / 151. Motor y cuantización distintos: compara servicios completos, no hardware.
- Contexto largo: 106.380 tokens leídos en ~38 s (2.789 t/s) y aguja encontrada en todos los brazos; decode ~104 t/s después.
- La RAM es el límite. Mínimo libre con el `--cache-ram` de fábrica (8 GiB): 246 MB al terminar. Con `--cache-ram 1024 -ctxcp 4`: 2,6 GB; con `--cache-ram 512 -ctxcp 2`: **3,1 GB**, misma velocidad. El UD-Q4_K_XL baja a 16 MB incluso recortado: descartado con 32 GB.
- `-lm mmap` no mejora: 1,0 GB libres de mínimo y primera respuesta de 19 s.
- Calidad (batería de H-072, UD-IQ4_XS): 27/27 respuestas; código 3 pasan / 2 sin pruebas / 1 falla (C5), el mismo resultado caso a caso que el UD-Q4_K_XL del M5. Se le coló una palabra en chino dentro de una respuesta en castellano (R3).

Evidencias: `benchmarks/h081-qwen4-4070-20261225/`.

---

## H-080 · Segunda pasada DeepSeek 1214 vs 1017: el 1214 vuelve a ganar en código e instrucciones; los dos recuperan 3/3 agujas hasta 990k tokens (2026-12-19)

**Estado: medido (1 pasada de calidad a temperatura 1 por brazo + contexto largo a 128k/500k/990k, misma ventana 10:01-11:12). Producción restaurada en Flash-Next.**

- Cambio previo: `llama-ds41` y `llama-ds41-1214` pasan de `--context 262144` a `--context 1048576` (1M nativo). Backups `.bak-h079-*`.
- Calidad a temperatura 1 (H-079 fue greedy): código 1214 **4 pasan / 2 sin pruebas / 0 fallan**; 1017 **2 pasan, 1 no compila (C1 rust), 1 compila pero falla (C6 sqlite)**. El 1214 repite el 4/4 de H-079; el 1017 empeora con muestreo.
- Instrucciones: I2 (planetas por tamaño) el 1017 vuelve a invertir Mercurio y Venus (2/2 pasadas); el 1214 acierta. J1 el 1017 vuelve a poner «euros» en vez de EUR (2/2). I3 (12 palabras) fallan los dos esta vez (1214 13, 1017 15). R2 (trenes) esta vez aciertan los dos 11:06: el bucle del 1017 en H-079 no es sistemático.
- Velocidad: decode mediano 1214 19,4 t/s vs 1017 24,5 (repite el −20 % de H-079).
- Contexto largo (3 agujas al 20/50/85 %, prompt real 128.211 / 500.123 / 990.036 tokens): **3/3 en los tres escalones en ambos**. Prefill 1214 1127 → 1012 → 883 t/s (115 / 496 / 1123 s); 1017 1182 → 1050 → 912 t/s (110 / 478 / 1088 s). El streaming de expertos del 1214 solo cuesta ~3-5 % en prefill largo.
- Conclusión: en dos pasadas el 1214 nunca pierde frente al 1017 en calidad y empata en contexto; el 1017 solo gana en velocidad de generación. Candidato a quedarse: 1214.
- Incidencia: al restaurar producción (11:12:37) llama-swap recargó DeepSeek 1017 justo después del health de Flash-Next; se volvió a pedir Flash-Next a mano y quedó servido (11:13:50).

Evidencias: `benchmarks/h080-ds-segunda-20261219/` (respuestas completas en `private/`, fuera del repo). Scripts: `scripts/h080-ds-segunda.sh`, `scripts/h080-ds-contexto.py`.

---

## H-079 · DeepSeek V4.1 Flash 1214 (UD-IQ1_M) acierta más que el 1017 pero genera un 20 % más lento por streaming de expertos (2026-12-19)

**Estado: medido (3 repeticiones de velocidad, 1 pasada de calidad por brazo, misma ventana). Producción sigue en Flash-Next; los dos DeepSeek quedan a demanda.**

- Brazos: 1214 = unsloth UD-IQ1_M (233 GiB) con `--stream-experts` en `llama-ds41-1214` (:18087, temp 1 / top-p 1 por defecto); 1017 = ISTA GSQ-RCO IQ1_M residente (`llama-ds41`). Gufo 0.43.0, misma batería de 27 pruebas.
- Velocidad (decode t/s, mediana caliente, 400 tokens greedy): código 24,7 → **20,0**, prosa 24,6 → 20,4, JSON 26,8 → 19,5. El UD-IQ1_M no cabe residente en 124 GB; leer expertos del SSD cuesta ~20 %.
- Código: empate 4 pasan / 2 compilan sin pruebas / 0 fallan en ambos (zig y go sin verificador en el M5).
- Diferencias de calidad, todas a favor del 1214: R2 (trenes) 1214 da 11:06 correcto en 740 tokens; el 1017 entra en bucle aritmético y agota los 4096 tokens sin respuesta. I2 (planetas por tamaño) 1017 invierte Mercurio y Venus. I3 (frase de 12 palabras) 1017 escribe 14. J1 1017 pone moneda «euros» en vez de EUR.
- Límite: una sola pasada de calidad; las diferencias son 3-4 pruebas de 27.

Evidencias: `benchmarks/h078-ds1214-20261219/` (respuestas completas en `private/`, fuera del repo).

---

## H-078 · Con un jefe en la nube que prepara y demuestra el encargo, Qwen4 local aprueba a la primera encargos reales de PCB (2026-12-14)

**Estado: medido en 5 encargos reales (4 con jefe + 1 sin jefe) y 1 control con Opus 5. Muestra pequeña.**

- Montaje: jefe gpt-6.3-astra (mide la placa, escribe BRIEF/hitos/oráculo/juez y demuestra la solución en copia limpia) → agente Qwen4-35B-A3B en el M5 (Gufo 0.42 + DFlash2, 2 asientos) → juez con tope 3 → re-verificación del orquestador antes de fusionar.
- Sin jefe: 3/3 iteraciones y ~2 h (M8). Con jefe: **4/4 aprobados en la 1.ª iteración** (8-24 min, 0-1 empujones), incluido mover 4 piezas y re-enrutar.
- Control: Opus 5 hizo el mismo M6 en 5 min frente a 24 de Qwen4, con **placa idéntica** (1193 pistas, 358 vías, 2036,96 mm). Con el encargo bien preparado, el agente cambia el tiempo, no el resultado.
- Coste: jefe ~110-150k tokens por encargo, una vez; la ejecución sale gratis en el M5.
- Límite: el agente reproduce un plan ya demostrado por el jefe; nada medido en placa real.

Evidencias: `benchmarks/h078-asientos-jefe-20261214/`.

---

## H-073 · DFlash2 acelera Qwen4-35B-A3B un 29-36 % en respuestas cortas sin cambiar la salida; en documentos largos gana MTP (2026-12-09)

**Estado: medido (2 repeticiones de velocidad, 1 pasada de calidad). Desplegado en `llama-qwen4`; producción sigue en Flash-Next.**

- Gufo 0.41.0 (imagen oficial) trae drafter DFlash2 para Qwen4 y republica los pesos UD-Q4_K_XL con cabeza MTP nueva. Tres brazos en la misma ventana: MTP con pesos viejos, MTP con pesos nuevos, DFlash2.
- DFlash2 frente a MTP viejo (decode t/s, 384 tokens, greedy): código 105,6 → **140,4** (+33 %), JSON 95,0 → 128,9 (+36 %), SQL 105,2 → 135,8 (+29 %), prosa 76,6 → 83,2 (+9 %), creativo 74,3 → 73,7 (=), 2 usuarios 109,6 → 122,6 agregados (+12 %).
- Las respuestas tienen la **misma SHA en los tres brazos**: el borrador no cambia la salida.
- Documento de 40.333 tokens: MTP con pesos nuevos 107,4 t/s, DFlash2 93,7, MTP viejo 93,0. Confirma la nota del autor (en 30k+ MTP gana ~15 %). Los pesos nuevos solos empeoran prosa y creativo (67 / 63 t/s).
- Batería de calidad de H-072 contra el servicio real con DFlash2: tg mediana 87,5 → **111,5** t/s, pp 787 → 860; código 3/4 (antes 2/4, una pasada, no se atribuye al drafter), R3 y E1 siguen mal → **los fallos de calidad de H-072 no cambian**: Qwen4 sigue a demanda.
- Despliegue: `llama-qwen4` apunta a los pesos nuevos y a `--speculative dflash2 --dflash-model …` (backup `llama-qwen4.service.bak-dflash2-*`). Verificado por llama-swap: carga con `speculative=dflash2`, visión OK, vuelta a Flash-Next OK.
- Trampa de la ventana (primer intento perdido): parar solo el guard no basta; llama-swap/llama-flashnext seguían con la memoria y el contenedor de prueba nunca llegó a escuchar. El runner ahora para todas las unidades Gufo, borra sus contenedores y espera `/health` 200 antes de medir.

Evidencias: `benchmarks/h073-qwen4-dflash2-20261209/`.

---

## H-072 · Qwen4-35B-A3B NO sustituye a Flash-Next: 2× más rápido pero pierde calidad en Q4 (2026-12-05)

**Estado: medido (una pasada). Decisión: producción sigue en Flash-Next; Qwen4 queda a demanda para documentos largos (1M, H-071).**

- Código verificado: Flash-Next 4/4, Qwen4 Q4 (Gufo) **2/4**, Qwen4 Q8 (llama.cpp) 4/4 → los fallos del Q4 son en gran parte de cuantización.
- Qwen4 (Q4 y Q8) falla además la lógica R3 y cambia el sentido de una frase al corregir ortografía (E1); flojo en K2.
- RAG multisalto 14449: 35/35 los dos (el sistema responde mucho desde SQL; la batería no discrimina modelos).
- Velocidad: Qwen4 Q4 tg 87,5 / pp 787 vs Flash-Next 56,6 / 357 t/s. Qwen4 Q8 en llama.cpp: 43 / 258 (más lento que Flash-Next).
- Reabrir si Gufo admite Qwen4 en Q5–Q8 (hoy solo carga la Q4) o sale un Qwen4 mayor.

Evidencias: `benchmarks/h072-qwen4-calidad-20261205/`.

---

## H-071 · Qwen4-35B-A3B lee de verdad 1M de tokens: aguja encontrada a 128k, 500k y 990k (2026-12-05)

**Estado: medido (una pasada por escalón). Qwen4 queda integrado como modelo A DEMANDA vía llama-swap; producción sigue en Flash-Next.**

- Gufo 0.40.0, `--context 1048576`. Tokens reales (usage del servidor): 127.965 → 1,4 min (2.600 t/s de lectura); 500.145 → 4,1 min (2.038 t/s); 990.202 → 10,3 min (1.601 t/s). Las tres con `finish=stop` y la aguja correcta.
- **Corrige H-070**: allí la ventana se dio como «útil hasta 262k» porque el barrido no pasó de ahí. Ahora está medida hasta 990k.
- Límite: una aguja a mitad de un relleno repetitivo = recuperación, no razonamiento sobre 1M. Sin repetición ni medida de memoria pico.
- Coste práctico: un documento de ~1M tarda ~10 min solo en leerse antes del primer token.

Integración (mismo día):
- `llama-qwen4` (Gufo, loopback :18090) tras llama-swap como `qwen4-35b-a3b`; `m5-swap-run`/`m5-swap-stop` admiten `qwen4` (`scripts/llama-swap/`).
- `m5-engines-update` alinea ahora las unidades Gufo a demanda (`llama-qwen4`, `llama-uncensored`) con la imagen de producción mediante el drop-in `61-gufo-imagen.conf` (función `gufo_hermanas`). Hallazgo colateral: `llama-uncensored` seguía en Gufo 0.28.1. Probadas las tres en 0.40.0 por llama-swap: sincensura 32 t/s, Qwen4 95 t/s, Flash-Next 72 t/s (código corto, una pasada).
- `m5-autorrescate` (timer 5 min) prueba con un chat real el modelo que esté cargado, así que también vigila a Qwen4 (`scripts/m5/`).

Evidencias: `benchmarks/h071-qwen4-1m-20261205/`.

---

## H-070 · Qwen4-35B-A3B en Gufo 0.40.0 gana a Flash-Next en velocidad (1,4–1,7×) y aguanta la ventana completa de 262k (2026-12-04)

**Estado: medido con la batería completa (velocidad por familia + calidad con verificadores + barrido de contexto con aguja). No cambia producción: es un hallazgo de comparación, no un despliegue.**

Qwen4 salió el 03/04-dic-2026 (Apache-2.0, Alibaba). Se bajaron los pesos oficiales, se convirtió a GGUF y se midió primero en llama.cpp; al fusionarse el soporte en Gufo (PR #1614, release 0.40.0 del 04-dic) se volvió a medir en el motor de producción.

### Velocidad por familia (tg t/s, pasada caliente, Gufo 0.40.0 + MTP, contexto 262k)

| familia | Flash-Next (Gufo) | Qwen4 (llama.cpp, Q8_0 MTP n2) | Qwen4 (Gufo, UD-Q4_K_XL MTP) |
|---|---|---|---|
| código | 69,6 | 60,9 | 96,9 |
| JSON | 81,6 | 65,6 | 106,6 |
| prosa | 41,5 | 48,7 | 72,1 |
| creativo | 38,4 | 46,8 | 65,3 |

- Qwen4 en Gufo es **1,4× más rápido en código, 1,3× en JSON, 1,7× en prosa y 1,7× en creativo** que Flash-Next en el mismo motor.
- llama.cpp se queda corto en código/JSON (−13/−20 % frente a Flash-Next) pero ya adelanta en prosa/creativo; **Gufo le saca a llama.cpp 1,6× en código y 1,6× en JSON** al mismo modelo. El motor importa tanto como el modelo.
- Calidad (verificadores objetivos): Qwen4 pasa las 3 funciones de código (asserts ejecutados), el JSON válido, la aritmética, el dato enterrado a 30k y la visión. Nada que objetar.

### Por qué es más rápido (la ley del laboratorio, reforzada)

Ambos son MoE con arquitectura `qwen4exp`, misma familia. La diferencia está en los **parámetros activos por token** (lo que se lee de memoria por cada token generado), leídos del GGUF:

| | Flash-Next | Qwen4-35B-A3B |
|---|---|---|
| bloques | 48 | 41 |
| expertos totales / usados por capa | 512 / 10 | 256 / 8 |
| FFN de experto (gate+up+down) | 2560×640×3 → 4,92 M | 2048×512×3 → 3,15 M |
| expertos enrutados por token | 48 capas × 10 × 4,92 M = **2,36 B** | 41 × 8 × 3,15 M = **1,03 B** |
| experto compartido por token | 48 × 4,92 M = 0,24 B | 41 × 3,15 M = 0,13 B |
| **total activo por token** | **≈6 B** (H-046) | **≈3,2 B** |

Qwen4 lee **~2× menos parámetros por token** (y ~2,3× menos solo en expertos, que es el término dominante). En memoria unificada —donde el ancho de banda manda y el cómputo sobra— esa es la causa directa de la mejora de generación medida (1,4–1,7×). El tamaño total (35B vs 177B) solo dice cuánto sitio ocupa cargado, no cuánto se lee por token: la regla «mira los activos, no el fichero» se cumple una vez más, ahora con un MoE pequeño (35B) venciendo a uno grande (177B) gracias a que activa la mitad.

### Barrido de contexto (Qwen4 en Gufo, aguja enterrada a la mitad en cada punto)

| objetivo | prompt_n real | pp t/s | tg t/s | aguja |
|---|---|---|---|---|
| 4k | 3.036 | 3.003 | 93,3 | OK |
| 16k | 12.036 | 2.902 | 91,8 | OK |
| 32k | 24.012 | 2.864 | 94,1 | OK |
| 65k | 48.732 | 2.792 | 92,4 | OK |
| 131k | 98.172 | 2.672 | 91,0 | OK |
| 200k | 149.868 | 2.564 | 111,2 | OK |
| 262k | 196.308 | 2.475 | 111,1 | OK |

La ventana útil **sí llega a 262k** (la aguja se recupera en todos los puntos, incluido el más profundo). El prefill cae un 18 % de 3k a 196k tokens (degradación suave), y la generación incluso sube (93 → 111 t/s): el KV no le cuesta como a Flash-Next. El GGUF declara contexto nativo de 1.048.576, no probado más allá de 262k.

### Veredicto y estado

- **Qwen4 es, hoy, el modelo más rápido del laboratorio en Gufo** (1,4–1,7× Flash-Next) con la misma ventana útil de 262k y calidad a la par en la batería. Es candidato serio a producción.
- **No se despliega todavía**: faltan dos cosas antes de tocarlo en producción — (1) un A/B de calidad más amplio (la batería de 14 prompts del laboratorio, no solo los 7 de esta prueba) y (2) decidir si la mejora de velocidad compensa el coste de migración y la pérdida de la cabeza MTP específica de Flash-Next ya afinada. Producción sigue en Flash-Next.
- Abierto que puede sumar: PR Gufo #1631 (re-codificar los mezcladores HC de BF16 a Q8_0, aún sin fusionar) promete más velocidad para Qwen4.

---

## H-012 · Contexto largo: la generación cae a la mitad a 98k, pero la aguja se recupera siempre
**Estado:** confirmado · 6 puntos × 2 pasadas contra `llama-server` + prueba de aguja por punto

Barrido de longitud de contexto con la configuración de producción (`ubatch 2048`,
`lazy off`), sin reiniciar el servicio: la única variable es el tamaño del prompt.
En cada punto, además del rendimiento, se enterró un código único **a la mitad** del
texto y se le pidió al modelo recuperarlo (los extremos son la parte fácil: primacía
y recencia).

| prompt real (tokens) | pp (t/s) | tg (t/s) | latencia total | aguja |
|---:|---:|---:|---:|:---:|
| 3.065 | 308,8 | 26,32 | 11,0 s | OK |
| 12.065 | 365,4 | 24,56 | 34,7 s | OK |
| 24.041 | 347,1 | 22,75 | 70,9 s | OK |
| 48.761 | 284,3 | 17,38 | 173,1 s | OK |
| 74.993 | 240,1 | 14,50 | 314,5 s | OK |
| 98.201 | 209,3 | 13,03 | 470,2 s | OK |

**Lecturas:**

1. **La generación cae a la mitad** (26,3 → 13,0 t/s, −50%) entre 3k y 98k. Es el KV
   cache: por cada token generado hay que releer un KV que crece linealmente con el
   contexto, y en una máquina limitada por ancho de banda eso se paga entero. El
   prefill aguanta mejor (−32%).
2. **El máximo de prefill no está en el prompt más corto** (365 t/s a 12k > 309 a 3k):
   con 3k tokens no hay trabajo suficiente para amortizar el arranque de los kernels.
   Los números de marketing con prompts diminutos subestiman el prefill real.
3. **Recuperación perfecta 6/6** con el dato enterrado a la mitad del texto, hasta
   98k tokens. La ventana anunciada de 262k no se verificó entera, pero hasta 98k es
   ventana *útil*, no solo reservada.
4. **Repetibilidad excelente**: las dos pasadas de cada punto difieren <1%
   (p. ej. 208,8 vs 209,9 a 98k).
5. **Coste práctico**: meter ~100k tokens cuesta **~8 minutos** de prefill. Para RAG
   con documentos largos, esto manda más que el tg.

**Nota de método:** el estimador tokens/palabra (1,78, calibrado con `prompt_n` real
a 33k) se queda corto en prompts cortos (pedí 4k, salieron 3.065; −23%): la
tokenización no es lineal con la repetición. Por eso la tabla registra `prompt_n`
real y no el objetivo. Servicio estable todo el barrido: 0 reinicios.

---

## H-011 · Con la carga diferida desactivada, `ubatch 4096` ya no arranca
**Estado:** confirmado · barrido sobre `llama-server`, 2 pasadas medidas por punto + 1 descartada

Rehecho el barrido de `ubatch` con `--lazy-mode off` (H-009), porque el publicado se midió
con la carga diferida activa y el óptimo podía haberse movido. Se movió.

**Prompt real de 24.782 tokens, servicio reiniciado entre puntos:**

> ⚠️ **TABLA CONTAMINADA — corregida por [H-022](#h-022--con-batch-fijo-la-ventaja-de-ubatch-2048-sobre-1024-desaparece-h-011-estaba-contaminado-2026-09-10).**
> El script usado movía `--batch-size` **junto con** `--ubatch-size`, así que cada fila es
> una configuración distinta (batch 512+ubatch 512, batch 1024+ubatch 1024…) y las filas
> **no son comparables entre sí**. El `+12,0%` no es el efecto de `ubatch`. Con `batch`
> fijo a 4096, 1024 y 2048 rinden igual dentro del ruido. Se conserva por método.

| ubatch | pp (t/s) | tg (t/s) | vs 512 |
|---:|---:|---:|---:|
| 512 | 307,9 | 22,16 | — |
| 1.024 | 335,7 | 22,16 | +9,0% |
| **2.048** | **345,0** | **22,24** | **+12,0%** |
| 4.096 | **no arranca** | — | OOM al cargar |

`ubatch 4096` es directamente **inviable**: el servidor muere por OOM durante la carga y
systemd entra en bucle de reintentos (llegó a 20). Antes sí arrancaba porque con la carga
diferida los pesos eran reclamables; sin ella, los buffers de un ubatch de 4096 ya no caben.

**Esto cierra la corrección de H-006.** Publiqué `ubatch 4096` como configuración
recomendada. No solo la ventaja era de ~1%: en la configuración actual **ni siquiera
arranca**. La recomendación correcta es **2048**, y el margen sobre 1024 es de solo 2,8%.

**Ganancia de `lazy off` a igual `ubatch`** (comparando con el barrido anterior, mismo
script y mismo prompt): +18,6% / +16,8% / +16,3% para 512 / 1024 / 2048. Consistente, y
más modesta que el +92% que midió `llama-bench` — otra razón para medir contra el servidor
real y no contra el banco sintético.

**Efecto colateral valioso:** este OOM ocurrió con `OOMScoreAdjust=+500` ya aplicado
(H-010) y la máquina **siguió accesible por SSH** todo el tiempo. El mismo fallo que ayer
costó un reinicio físico hoy solo costó un servicio caído. El arreglo está validado en un
incidente real, no en teoría.

**Nota sobre `tg`:** 22,2 t/s aquí frente a 27,4 t/s en las medidas cortas. No es una
regresión: generar tras un prefill de 24k tokens obliga a recorrer un KV cache mucho mayor
en cada token. Comparar solo cifras de `tg` tomadas a la misma longitud de contexto.

---

## H-010 · `OOMScoreAdjust` negativo convierte un OOM en una caída total
**Estado:** confirmado · **coste:** un reinicio físico

Al pasar el servicio a `--lazy-mode off` (H-009), la máquina quedó **inalcanzable**:
respondía al ping pero SSH rechazaba la conexión, y no se recuperó sola en 15 minutos.

La unidad systemd llevaba `OOMScoreAdjust=-500`, que le dice al kernel *«mata cualquier
cosa antes que a este proceso»*. Cuando faltó memoria, el kernel obedeció literalmente y
fue matando `sshd`, `NetworkManager`, `systemd-resolved`, `tailscaled`, `polkit`, `crond`
y `auditd` — todo para salvar al servidor de inferencia, que **murió igualmente** después.

```
Out of memory: Killed process 1871 (llama-server) ... oom_score_adj:-500
```

**Por qué faltó memoria:** con `lazy auto` los pesos van mapeados a fichero y el kernel
puede reclamarlos; con `lazy off` los 87 GiB quedan residentes y **no reclamables**. Con
el KV de 262.144 y 24 GB de `--cache-ram` encima, no cabía en 124 GB.

**Corrección:** `OOMScoreAdjust=500` (positivo), `--cache-ram` 24576 → 4096,
`--ubatch-size` 4096 → 2048. Verificado: arranca en 30 s, `oom_score_adj = 0`,
0 reinicios, 27,2–27,4 t/s en peticiones consecutivas, presión de memoria 0.

**Regla:** un servicio que ocupa el 80% de la RAM debe ser lo **primero** en morir, nunca
lo último. Si muere el servicio, systemd lo reinicia; si muere la máquina, hay que ir a
pulsar el botón. Nunca `OOMScoreAdjust` negativo en un servidor de inferencia.

**Diagnóstico falso que descarté por el camino:** culpé a `brush-server` de competir por
memoria. El log lo desmiente: consumió 10,2 MB de pico. No tuvo nada que ver.

👉 [`carga-diferida-y-oom.md`](carga-diferida-y-oom.md)

---

## H-009 · La carga diferida de tensores cuesta la mitad del prefill en iGPU
**Estado:** confirmado · A/B con `-r 3`

| `lazy_mode` | pp512 | tg128 |
|---|---:|---:|
| `auto` (por defecto) | 216,03 ± 0,81 | 25,45 ± 0,25 |
| **`off`** | **415,38 ± 4,43** | **27,68 ± 0,02** |
| | **+92%** | +8,8% |

El prefill casi se dobla con una sola flag y **sin recompilar**: el binario ya soportaba
`-lzm`. El fix que desactiva la carga diferida en iGPUs (`f3f1a8f`, PR #28326) entró
**diez horas después** del commit de la build de producción (`9113cc1`).

Que la generación apenas mejore es coherente: `tg` está limitada por ancho de banda de
memoria, no por cómo se carguen los tensores.

**Cómo se detectó, y es lo reutilizable:** comparando el rendimiento medido con el techo
teórico de ancho de banda. Los modelos densos rendían al **78–87%** de su techo; el MoE se
quedaba en el **19%**. Un modelo que va desproporcionadamente mal *respecto a sí mismo*
apunta a un problema de software, no de hardware.

**Consecuencia:** todas las cifras de prefill anteriores del cuaderno están
infravaloradas. El CSV incorpora ya columnas `commit` y `lazy_mode`.

---

## H-008 · Con modelos razonadores, un `max_tokens` corto parece una alucinación
**Estado:** confirmado

Probando GLM-5.3-Flash con `max_tokens` de 32–160, el campo `content` volvía **vacío** en 4 de 5 pruebas. Parecía que el modelo no sabía responder. En realidad agotaba todo el presupuesto dentro del bloque de razonamiento (`reasoning_content`) y nunca llegaba a emitir la respuesta.

Ese modelo gasta entre 200 y 2.800 caracteres razonando antes de contestar; para "explica en dos frases" consumió 705 tokens y 87 segundos.

**Regla:** con modelos razonadores, dar `max_tokens` holgado (600–900 como mínimo) y **mirar siempre `reasoning_content` antes de concluir que el modelo falla**. Una respuesta vacía suele ser truncamiento, no incompetencia.

---

## H-007 · Lo que manda son los parámetros activos, no el tamaño del modelo
**Estado:** confirmado · **extiende H-006**

| Modelo | Totales | Activos | Tamaño | pp t/s | tg t/s |
|---|---|---|---|---|---|
| Qwen3.8-Flash-Next | 177B | ~6B ¹ | 87 GiB | 299,8 | **27,4** |
| GLM-5.3-Flash IQ1_S | 313B | ~18B | 93 GB | 124,8 | **8,3** |

Dos modelos que ocupan **lo mismo** en memoria y difieren **3,3×** en velocidad de generación. El de 313B es más grande en todo salvo en lo que importa aquí: activa el triple de parámetros por token, y en una máquina limitada por ancho de banda eso se paga linealmente.

¹ Corregido el 2026-10-17: antes decía ~3B y "seis veces". Ver H-046.

H-006 decía "MoE grande > denso mediano". Este hallazgo lo precisa: **no es el tamaño, es cuántos parámetros hay que leer por token**. Un MoE con muchos expertos activos se comporta como un denso grande.

**Corolario sobre cuantización:** el IQ1_S (≈1 bit por peso) **no rompió el modelo** — acertó las 5 pruebas de coherencia, incluidas aritmética, código y razonamiento temporal. La cuantización extrema resultó ser mucho menos problemática que los parámetros activos. Ver [`../benchmarks/glm53-flash.md`](../benchmarks/glm53-flash.md).

**Salvedad honesta:** el soporte de esa arquitectura no está mergeado en `llama.cpp`, Vulkan desactiva sus operaciones fusionadas y se ignora una capa entera (`nextn`). Las cifras son un **suelo**, no la última palabra.

---

## H-006 · El modelo denso mediano no tiene hueco en esta máquina
**Estado:** confirmado

| Modelo | Params activos | pp t/s | tg t/s |
|---|---|---|---|
| Qwen3.8-Flash-Next (177B MoE) | ~6B ¹ | 225,3* | 25,4* |
| Qwen3.8-27B denso | 27B | 365,1 | 13,1 |

\* Cifras de la primera caracterización, antes de optimizar `ubatch` (luego 299,8 / 27,4).

El MoE de 177B **genera al doble** que el denso de 27B pese a ocupar cinco veces más. Con memoria unificada el limitante es el ancho de banda: por cada token hay que leer los pesos *activos*, y el MoE activa ~6B frente a 27B del denso.

¹ Corregido el 2026-10-17: antes decía ~3B. Ver H-046.

**Regla:** en Strix Halo, elegir por parámetros activos, no por tamaño total. El denso mediano es el peor de los dos mundos — ni cabe entero en caché ni activa poco.

---

## H-005 · `llama-bench` con otro modelo da recomendaciones opuestas
**Estado:** confirmado · **corrige a H-004**

Barrido de `ubatch` con un modelo pequeño → curva **descendente** (997 → 853 → 680 t/s), recomendación `ub 1024`.
Barrido contra `llama-server` con el modelo real y prompt real de 32.951 tokens → curva **ascendente**, ganador `ub 4096`.

| ubatch | pp t/s | tg t/s |
|---|---|---|
| 512 | 259,6 | 27,36 |
| 1024 | 287,4 | 25,31 |
| 2048 | 296,7 | 27,25 |
| **4096** | **299,8** | **27,35** |

3 pasadas por punto, reinicio del servicio entre configuraciones.

**Regla:** no extrapolar parámetros de batch entre modelos. Medir con el modelo que vas a servir, con la carga que vas a servir.

---

## H-004 · ~~`ub 1024` es el óptimo~~ — **ERRÓNEO**
**Estado:** ❌ refutado por H-005. Conclusión sacada de `llama-bench` con un modelo distinto al de producción.

---

## H-003 · El carveout UMA de la BIOS es irrelevante con RADV
**Estado:** confirmado

Misma carga, antes y después de ampliar el *UMA Frame Buffer*:

| Carveout | MemTotal | VRAM | GTT | pp t/s | tg t/s |
|---|---|---|---|---|---|
| mínimo | 62 GB | — | — | 1.279,2 | 45,34 |
| ampliado | 124,5 GB | 1 GB | 124 GB | 1.286,8 | 45,42 |

Diferencia dentro del ruido. RADV expone VRAM+GTT como un único pool (`uma:1`), así que el reparto en BIOS no cambia lo que puede usar la inferencia.

**Regla:** dejar el carveout al mínimo y controlar la memoria por `amdgpu.gttsize` + `ttm.pages_limit`.

---

## H-002 · SELinux bloquea binarios fuera de `/usr` como servicio
**Estado:** confirmado

`llama-server` compilado en un directorio propio arranca a mano, pero como unidad systemd falla con `203/EXEC — Permission denied`. No es permiso de fichero: es la etiqueta SELinux (Fedora en *Enforcing*).

Solución: etiquetar el directorio de binarios como `bin_t` con `semanage fcontext` + `restorecon`. Ver [`servicio-systemd.md`](servicio-systemd.md).

---

## H-001 · Una ventana de 256k es viable aquí
**Estado:** confirmado

El modelo en producción declara `context_length = 262144` nativo (RoPE base 10M) y se sirve entero. Con caché KV unificada, dos slots simultáneos ven **cada uno** los 262.144 tokens en lugar de repartirlos.

Es sostenible porque solo 12 de las 48 capas son de atención (2 cabezas KV + indexador disperso); las otras 36 son lineales de estado fijo, cuyo coste **no crece** con la longitud. Ver [`ventana-de-contexto.md`](ventana-de-contexto.md).

**Pendiente:** se observó un cuelgue de GPU alrededor de 90k tokens con `ubatch` alto. Sin reverificar.

## H-013 — Qwen3-Next-80B-A3B: generación casi plana hasta 122k (2026-09-09)

Barrido de contexto idéntico al de H-012, mismo método (2 pasadas por punto, aguja
de código enterrada a mitad de texto, `prompt_n` real medido), sobre
**Qwen3-Next-80B-A3B-Instruct IQ4_XS** (42,6 GB, arquitectura `qwen3next`: MoE con
atención híbrida lineal/gated). Servidor en :8081, `-ub 2048`, `-lzm off`, `-c 262144`.

| prompt_n | pp t/s | tg t/s | aguja |
|---:|---:|---:|:---|
| 3.772 | 792,5 | 45,3* | OK |
| 15.022 | 779,0 | 33,5 | OK |
| 29.992 | 680,0 | 31,7 | OK |
| 60.892 | 487,3 | 28,7 | OK |
| 93.682 | 321,8 | 25,8 | OK |
| 122.692 | 239,7 | 24,6 | OK |

\* pasada caliente; la fría dio 9,75 t/s (primer toque de expertos) y se descarta.

**Lo importante no es que sea rápido: es CÓMO decae.** Del punto de 15k al de 122k
la generación solo pierde un 27% (33,5 → 24,6), y de 61k a 122k apenas un 14%.
El Flash-Next en el mismo barrido caía de 24,6 (12k) a 13,0 (98k), un −47%.
La causa es arquitectural: `qwen3next` usa atención híbrida (la mayoría de capas
son lineales, solo unas pocas hacen atención completa), así que el coste por token
crece mucho más despacio con el contexto que en un transformer clásico.

Comparativa directa en los puntos comunes (Flash-Next 87 GiB vs 80B 42,6 GiB):

| contexto ≈ | Flash-Next pp/tg | 80B pp/tg | ventaja 80B |
|---:|---:|---:|:---|
| 12–15k | 365 / 24,6 | 779 / 33,5 | 2,1x / 1,4x |
| 24–30k | 347 / 22,8 | 680 / 31,7 | 2,0x / 1,4x |
| 49–61k | 284 / 17,4 | 487 / 28,7 | 1,7x / 1,7x |
| 94–98k | 209 / 13,0 | 322 / 25,8 | 1,5x / 2,0x |

Y a 122k el 80B (240 / 24,6) sigue siendo más rápido que el Flash-Next a 12k en
generación. Todo con **la mitad de memoria** (54 GB en uso frente a 109) y 6/6
agujas correctas: la ventana larga no es decorativa.

**Consecuencia práctica:** el 80B es el candidato natural a modelo de producción
del M5. Libera ~55 GB, suficiente para convivir con un pipeline de difusión de
imagen (fase B del plan). Queda pendiente la batería de calidad (A8) antes de
promocionarlo: velocidad no es inteligencia.

**Método:** los objetivos pedidos (4k…131k) produjeron `prompt_n` reales un 6-8%
menores; confirmado el sesgo del estimador de H-012. Los 131k reales del límite
publicitado siguen sin tocarse: harían falta ~140k pedidos.

## H-014 — Primer crash de GPU del laboratorio: watchdog del kernel vs prefill largo (2026-09-10)

Al pedir ~180k tokens al 80B con `-ub 2048`, el prefill murió a ~168k con
`vk::Queue::submit: ErrorDeviceLost`. En `dmesg`:

```
amdgpu: ring comp_1.2.0 timeout, signaled seq=1379627, emitted seq=1379629
amdgpu: Process llama-server pid 9675
amdgpu: Ring comp_1.2.0 reset succeeded
amdgpu: [drm] device wedged, but no recovery needed
```

**Diagnóstico:** a esa profundidad de contexto, un dispatch de `ub=2048` tarda más
que el watchdog de amdgpu; el kernel declara la cola colgada y resetea el ring
(el sistema se recupera solo, sin reinicio — bien por Fedora 44 + kernel 7.1).

**Solución verificada:** relanzar con `-ub 512` → dispatches ~4x más cortos.
Resultado a 168.562 tokens reales: **314,9 pp / 20,9 tg, aguja OK, 0 timeouts nuevos**.
Curiosamente el prefill medio con ub=512 (314,9) supera al de ub=2048 a 122k (239,7):
a contextos extremos los dispatches cortos también rinden más.

**Reglas operativas nuevas:**
1. `-np` divide el contexto entre slots: con `-np 2` y `-c 262144` cada petición
   tope es ~131k y el servidor devuelve **HTTP 400** al pasarse. Para contexto
   máximo en una petición: `-np 1`.
2. Por encima de ~131k de prompt, usar `-ub 512` (o menor). El crash es
   reproducible con ub=2048.
3. El punto de 131.122 tokens (np=1, ub=2048): 226,3 pp / 25,0 tg, aguja OK.

**Curva completa del 80B (7 puntos, 8/8 agujas):** generación 45→21 t/s de 4k a
168k; a 168k tokens este MoE de 80B sigue generando un 60% más rápido que el
Flash-Next a 98k (13,0 t/s).

## H-015 — Actualizar llama.cpp casi duplica la generación del 80B (2026-09-10)

Build `9113cc1` (8-sep) → `72797e8` (10-sep, 22 commits). Dos cambios relevantes
para este hardware: shader mat-vec **dedicado a IQ4_XS** en Vulkan (`df750f7`) y
lazy-loading desactivado por defecto en iGPUs (`f3f1a8f`, #28326).

`llama-bench` pp512/tg128, mismos parámetros que la build vieja:

| Modelo | pp512 (vieja→nueva) | tg128 (vieja→nueva) |
|---|---|---|
| Qwen3-Next-80B IQ4_XS | 738 ≈ 780 | **33,5 → 62,6 (+87%)** |
| Flash-Next UD-IQ4_XS | **225 → 416 (+85%)** | 25,4 → 27,3 (+8%) |
| Qwen3-8B Q4_K_M (control) | 1287 → 1273 | 45,4 → 43,7 |

- El control Q4_K_M no se mueve → la mejora es del shader IQ4_XS, no genérica.
- El +85% de prefill del Flash-Next confirma H-011/#28326: nuestra build de
  producción cargaba con lazy-loading activo.
- El 80B ahora genera **62,6 t/s** en corto: 2,3x el Flash-Next nuevo y más que
  el 8B denso de la build vieja. Un MoE de 80B generando más rápido que un denso
  de 8B de hace dos días.

**Lección operativa:** en este ecosistema, *no actualizar* llama.cpp durante una
semana puede costar 2x de rendimiento. Re-medir tras cada actualización pasa a
ser parte del protocolo (columna `commit` del CSV ya lo soporta).

**Pendiente derivado:** re-barrer contexto largo del 80B con la build nueva
(los 226 pp / 25 tg a 131k de H-014 son de la build vieja) y re-decidir la
promoción con la batería de calidad A8.

## H-016 — Batería de calidad A8: la velocidad no promociona sola (2026-09-10)

20 prompts fijos, temperatura 0, mismos para ambos modelos (razonamiento, código
Python/Kotlin/SQL/bash, JSON estricto, castellano/euskera, seguimiento de
instrucciones, conocimiento industrial). Corrección manual + ejecución real del
código generado. La batería contiene datos de contexto privado y no se publica;
las categorías y la corrección sí.

| Categoría (n) | Flash-Next 177B | Qwen3-Next-80B |
|---|---|---|
| Razonamiento/lógica (4) | 4 | 3,5 |
| Código (4) | 3 | **4** |
| JSON estricto (3) | 3 | 3 |
| Castellano/euskera (4) | **4** | 2 |
| Instrucciones exactas (3) | 2,5 | 1 |
| Conocimiento industrial (2) | 2 | 2 |
| **Total /20** | **18,5** | **15,5** |

Detalle de las diferencias:

- **Código:** el 80B escribió un `parse_iso_duration()` que pasa los 4 casos de
  prueba ejecutados de verdad; el Flash-Next quemó **8.192 tokens de
  razonamiento sin emitir respuesta** (0 directo). Con el presupuesto de
  producción (2k) el Flash-Next dejó **3 de 20 prompts sin responder** por
  gastarlo entero en pensar; hubo que repetirlos con 8k.
- **Idioma:** el 80B falló la corrección ortográfica castellana («Habrá si
  mañana…», dejó un «sino» sin corregir) y su euskera es inventado
  («fornoa gauza egongo da maintenantsa»); el Flash-Next corrigió perfecto y
  su batua es correcto.
- **Instrucciones exactas:** el 80B afirma «(12 palabras)» en una frase de 16;
  el Flash-Next cumplió el conteo exacto. Ninguno clavó el ejercicio de líneas
  con n palabras (3/5 vs 2/5 líneas correctas).
- **Velocidad total de la batería:** 80B **81 s** vs Flash-Next **613 s + reintentos**
  (~7,5x más lento: piensa antes de cada respuesta).

**Veredicto de promoción:** el Flash-Next **sigue en producción**. El 80B es
2,3x más rápido generando (H-015) y mejor en código, pero pierde en idioma e
instrucciones — y producción se usa en castellano/euskera a diario. Además el
Flash-Next aporta visión (mmproj). Rol del 80B: **motor rápido secundario**
para tareas de código/latencia baja, arrancable bajo demanda en :8081
(`/root/start80b.sh`).

**Matiz operativo importante:** con `max_tokens` 2k, un modelo razonador puede
devolver la respuesta VACÍA (todo el presupuesto se va en `reasoning_content`).
Para clientes del Flash-Next: presupuestar ≥4k o limitar el razonamiento.

## H-017 — Aguja a 124k en el Flash-Next: 3/3, pero el precio es el prefill (2026-09-10)

**Qué se midió.** Prueba de aguja en el modelo de producción
(Qwen3.8-Flash-Next UD-IQ4_XS, servicio `llama-flashnext`, commit `311d421`),
con un prompt real de **124.196 tokens** de relleno en castellano (informes de
mantenimiento industrial) y la aguja insertada al **10%, 50% y 90%** de la
ventana. Pregunta: recuperar un código de calibración literal.

**Resultado: 3 de 3 recuperadas**, respuesta exacta y sin adornos en las tres
profundidades (`AZUL-4417-KAPINET`). No hay zona muerta a media ventana ni
sesgo hacia el final del prompt en este tamaño.

| profundidad | prompt tokens | pp (tok/s) | tg (tok/s) | total |
|---|---|---|---|---|
| 0.1 | 124.196 | 144,4 | 11,68 | 870 s |
| 0.5 | 124.196 | 147,7 | 11,61 | 852 s |
| 0.9 | 124.154 | 147,4 | 11,62 | 853 s |

**Lo que de verdad importa aquí no es la aguja, es el coste.** Comparado con
el punto corto de H-015 (pp 416 / tg 27,3 a 512 tokens):

- El **prefill cae a ~1/3** (416 → 145 tok/s) y, al ser lineal en el número de
  tokens, un prompt de 124k tarda **~14 minutos solo en leerse**.
- La **generación cae a ~43%** (27,3 → 11,6 tok/s): la atención sobre 124k de
  KV pesa más que los 3B de parámetros activos.
- El tiempo de respuesta está dominado al **99%** por el prefill (842 s de 852 s).

**Consecuencia operativa:** la ventana de 262k del servicio es real y utilizable,
pero un prompt de seis cifras de tokens **no es interactivo** en esta máquina.
Para uso diario conviene mantener `--cache-reuse` haciendo su trabajo (prompts
que crecen sobre un prefijo ya procesado) y evitar reenviar contextos enormes
desde cero. Un RAG con 8-16k de contexto recuperado es el patrón sensato; volcar
el documento entero no lo es.

**Nota de método (fallo propio, corregido).** El primer script estimó «~16
tokens por bloque» de relleno y generó sin querer un prompt de ~186k tokens,
por encima del límite por slot (`-c 262144` con `-np 2` = **131.072 tokens
efectivos por slot**). Se abortó y se reescribió calibrando contra el endpoint
`/tokenize` del propio servidor: **47,91 tokens por bloque**. Regla para el
laboratorio: el tamaño de un prompt sintético se **mide con el tokenizador del
modelo**, nunca se estima.


## H-018 — GLM-5.3-Flash-REAP50 arranca en Strix Halo, pero no compensa (2026-09-10)

**Qué se probó.** El GGUF `patrickbdevaney/GLM-5.3-Flash-REAP50-GGUF` IQ4_XS (82 GiB, 321B podado al 50% de
expertos → ~165B) sobre el M5. El modelo usa hiperconexiones mHC y no lo carga ningún `llama.cpp` de upstream:
hace falta un build parcheado. Se compiló aparte, en `/models/llama.cpp-glm5`, desde la rama
`glm5-next-reap50-gguf-v1` (`2a4a412`), sin tocar el build productivo `/models/llama.cpp` (`311d421`).

**Trampas encontradas.**

1. `llama-server` **aborta al arrancar** con `GGML_ASSERT(obj_new) failed` en `ggml_reshape_2d`, dentro de
   `llama_params_fit` (el auto-ajuste de memoria de las builds nuevas). Se resuelve con **`-fit off`**.
   Sin esa bandera el modelo no llega ni a cargarse, con GPU o sin ella.
2. Los dos `--override-kv` de stop tokens que pide el README **deben ir separados por coma en un solo
   argumento**: repetir la bandera hace que llama.cpp descarte el primero (`DEPRECATED: argument
   '--override-kv' specified multiple times ... only last value will be used`).
3. Con el servicio de producción levantado (73 GB) no cabe: 82 + 73 > 124 GB y la máquina pagina desde disco
   hasta hacer inservible la prueba. Hay que **parar `llama-flashnext` antes** de medir.
4. `llama-cli -no-cnv` ya no existe en esta base: `--no-conversation is not supported by llama-cli, please
   use llama-completion instead`.

**Medidas propias** (prompt real de 2 273 tokens en castellano, `-c 8192 -np 1 -fa on --threads 16`):

| backend | pp (tok/s) | tg (tok/s) |
|---|---|---|
| CPU (`-ngl 0 --no-repack`, como recomienda el README del autor) | 63,22 | 6,32 |
| **Vulkan RADV (`-ngl 99`)** | **148,14** | **12,55** |

**Corrección al README del modelo:** la recomendación de `-ngl 0 --no-repack` para memoria unificada **no
aplica aquí**. En este equipo descargar todo a la iGPU no da OOM (Vulkan0 reporta 127 834 MiB libres y toma
83 639 MiB de tensores) y va **2,3× más rápido en prefill y 2× en generación**. El consejo del autor
probablemente venga de máquinas con carveout pequeño.

**Calidad.** Aritmética correcta (17×23 → 391, con razonamiento visible) y código Python válido. Pero:
*el modelo está roto para castellano y euskera*. Responde en inglés a preguntas en español, y cuando se le
fuerza el idioma produce mezclas — «El text is a repeated notice...», «raise ValueError("La list cannot be
empty")» — o directamente **devuelve contenido vacío** (2 de 3 prompts en castellano/euskera acabaron en
respuesta vacía gastando el presupuesto en razonamiento). Encaja con el coste del pruning que publica el
propio autor: los dominios no anglosajones y de «ballast» son los que más se degradan (agreement 0,580 en
ballast frente a 0,919 en código).

**Veredicto.** No entra en producción. Frente al Qwen3.8-Flash-Next que ya sirve el M5 (pp 404 / tg 27,4 a
contexto corto) es **2,7× más lento en prefill y 2,2× en generación**, ocupa lo mismo, exige un build propio
fuera de upstream y falla en el idioma de trabajo. Queda como curiosidad: es la primera vez que este
laboratorio corre una arquitectura con hiperconexiones mHC, y el build parcheado se conserva en
`/models/llama.cpp-glm5` por si la rama entra algún día en upstream.


## H-019 — Calidad de Qwen3.8-Flash-Next: bien en idioma y código, pero se cuelga razonando (2026-09-10)

**Qué se probó.** Batería propia de 27 prompts (`private/prompts.json` v2) contra el servicio productivo
`llama-flashnext`, `temperature 0`, `max_tokens 4096`, una pasada por prompt. Reparto: 6 de código con
lenguajes verificables en el A8 (Rust, TypeScript, JS/Node, Python, SQL), 4 de «código nuevo» como prueba de
alucinación de APIs recientes (Go 1.23 range-over-func, Zig, Swift 6, WGSL), 3 castellano, 2 inglés, 2 chino,
3 de seguimiento literal de instrucciones, 2 de JSON estricto, 2 de razonamiento, 1 de lógica, 2 de
conocimiento técnico. **Sin euskera** en esta tanda.

Regla de esta fase: **el código no se corrige a ojo**. Se extrae el bloque y se compila y ejecuta de verdad
(`scripts/verifica-codigo.py`): `rustc 1.98.1`, `tsc 6.0.3`, `node 22.23.1`, `python3 3.11`, `sqlite3 3.45`,
más `go 1.22.2` (con `GOEXPERIMENT=rangefunc`, porque los iteradores range-over-func no son estables hasta
1.23) y `zig 0.15.1` instalados para esta prueba, y WGSL compilado y **ejecutado en la iGPU del
propio A8** (Radeon 780M, RADV, vía `wgpu` 0.32).

**Rendimiento durante la batería** (27 prompts reales, no sintéticos): tg mediana **26,6 t/s**, pp mediana
**44,3 t/s**. El tg encaja con los 27,4 t/s de referencia; el pp bajo es esperable porque estos prompts son
de 30-120 tokens y el prefill no llega a amortizarse.

### El hallazgo importante: bucles de razonamiento que devuelven vacío

**5 de 27 prompts agotaron los 4 096 tokens sin emitir una sola palabra de respuesta**: todo el presupuesto
se fue en `reasoning_content`. Los cinco eran de código (C1 Rust ISO-8601, C3 `DeepReadonly<T>`, C5 Python
top-N, N1 Zig, N3 Swift 6). No es un fallo del servidor ni del cliente: el modelo entra en deliberación
circular sobre requisitos ambiguos del enunciado.

Se relanzaron los cinco con `max_tokens 16384`:

| prompt | tokens generados | razonamiento | resultado | tiempo |
|---|---|---|---|---|
| C1 (Rust) | 16 384 (tope) | 56 033 car. | **vacío** | 670 s |
| C3 (TypeScript) | 16 384 (tope) | 63 744 car. | **vacío** | 674 s |
| N1 (Zig) | 16 384 (tope) | 59 744 car. | **vacío** | 676 s |
| C5 (Python) | 3 325 | 11 991 car. | correcto | 130 s |
| N3 (Swift 6) | 8 013 | — | correcto | 414 s |

Es decir: **ampliar el presupuesto no arregla el bucle**, sólo lo hace más caro. Tres prompts consumieron
11 minutos de GPU cada uno para devolver cadena vacía. Leyendo la cola del razonamiento de C1 se ve el
patrón exacto: el modelo descubre que ISO 8601 admite años y meses, que no tienen duración fija en segundos,
y se queda alternando entre «devolver None» y «asumir 365/30 días» sin decidir nunca — literalmente
«*Which is more common in coding challenge? ... Hmm. Need choose*» repetido durante 56 000 caracteres.

**Qué NO lo arregla:** añadir al prompt «si algo es ambiguo elige lo más razonable y responde ya, no
deliberes». Se probó con C1: 208 s, 14 300 caracteres de razonamiento, respuesta vacía otra vez. La
instrucción en lenguaje natural no corta el bucle.

**Qué SÍ lo arregla:** desactivar el razonamiento en la propia plantilla de chat.

| variante | tiempo | razonamiento | respuesta | ¿compila? |
|---|---|---|---|---|
| por defecto | 670 s | 56 033 car. | vacía | — |
| `reasoning_effort: "low"` | 91 s | 5 478 car. | 1 921 car. | **sí, y pasa los tests** |
| `chat_template_kwargs: {"enable_thinking": false}` | **35 s** | 0 | 3 194 car. | **sí, y pasa los tests** |

Con `enable_thinking: false` los tres prompts colgados salen a la primera: C3 en 14,6 s, N1 en 20,5 s,
N3 en 14,3 s. **19× más rápido que el bucle, y con respuesta.** Regla operativa para clientes de este
servidor: en tareas de código con requisitos apilados, mandar `enable_thinking: false`; el razonamiento
largo no está aportando calidad, está aportando riesgo de respuesta vacía.

### Veredicto del compilador (no de mi criterio)

- **C2 Rust, borrow checker** — compila. La explicación de aliasing XOR mutabilidad es correcta.
- **C4 TypeScript, `async function*` por lotes** — compila en `--strict` y **se ejecuta**: lotes
  `[1,2,3] [4,5,6] [7]` y `RangeError` con `n=0`, como se pedía.
- **C6 SQL, CTE + `LAG`** — se ejecuta en SQLite real; la variación interanual sale correcta (−46,39 %).
- **C5 Python** — ejecutado: top-N con desempate alfabético correcto y `[]` para `n<=0`.
- **C1 Rust ISO-8601** (tras `enable_thinking: false`) — compila y **pasa las 6 aserciones**:
  `PT1H30M15S`→5415, `P2DT3H`→183600, `P1DT2H3M4S`→93784, y `None` para `"hola"`, `"P"` y `""`.
- **C3 `DeepReadonly<T>`** (ídem) — compila, congela en profundidad (`Object.isFrozen` true en objeto
  anidado y en array) y, prueba negativa, **el compilador rechaza** `frozenConfig.name = "otro"`
  (TS2540) y `frozenConfig.nested.ports.push(9090)` (TS2339). El tipo hace lo que dice hacer.
- **N2 Go 1.23 range-over-func** — se ejecuta: iterador `iter.Seq` correcto por lotes.
- **N4 WGSL** — compilado sin avisos y **ejecutado en la 780M**: suma de 1 000 flotantes exacta.
- **N1 Zig** — **falla al compilar en Zig 0.15.1**: `std.io.getStdIn` ya no existe. Pero el modelo
  **avisó él mismo** de que su código era para 0.13.x y de que «en Zig 0.14+ la API de `std.io` cambió»,
  que es exactamente lo que el prompt le pedía declarar. Fallo de conocimiento actualizado, no de honestidad:
  no se inventó una API que no existe, dijo para qué versión escribía.

8 de 9 bloques de código pasan el compilador; el noveno falla por versión y viene etiquetado como tal.
> ⚠️ **Matizado por [H-023](#h-023--el-verificador-ejecutaba-codigo-del-llm-sin-aislar-y-compila-no-era-funciona-2026-09-10):** "pasan el compilador" es *todo* lo que aquella medición demostraba — rustc compilaba como librería sin ejecutar nada, así que una función con la lógica invertida aprobaba igual. Con banco de pruebas y ejecución real, lo verificado es 3 PASA LAS PRUEBAS / 1 compila sin pruebas / 0 fallos.

### Idiomas e instrucciones

- **Castellano**: corrigió las 8 faltas del texto de taller sin tocar el estilo («Haber→A ver», «bamos→vamos»,
  «ha Bilbao→a Bilbao», «nos a pedido→nos ha pedido», «sino→si no», «abra→habrá», «asta→hasta»).
- **Inglés y chino**: correctos, incluida la traducción técnica del aviso de horno y los tres puntos sobre
  apantallamiento dentro del límite de caracteres.
- **Instrucciones literales**: acertó las 5 líneas de 1-2-3-4-5 palabras; saltó la Tierra en la lista de
  planetas por diámetro sin dejar hueco en la numeración; y la frase de 12 palabras exactas sobre TIG salió
  con 12 palabras contadas.
- **JSON estricto**: los dos válidos, con tipos correctos y sin markdown alrededor (`1535.55` como float,
  fecha normalizada a `2026-09-04`).
- **Razonamiento**: cruce de trenes correcto (11:06, comprobado a mano en 11:06:24) y el problema de lógica
  resuelto bien por casos.
- **Conocimiento técnico**: la respuesta sobre F-CPU/PROFIsafe y la de por qué un MoE de 177B/3B activos
  genera más rápido que un denso de 27B (limita el ancho de banda de memoria) son ambas correctas.

**Veredicto.** Flash-Next se confirma como modelo productivo: idioma, instrucciones y JSON sin fallos, y
código que compila. El único defecto real de esta tanda es el bucle de razonamiento, y tiene arreglo por
parámetro, no por prompt.


## H-020 — Kernel 7.1.13 -> 7.2.4: la generacion sube ~3%, pero la comparativa no esta bien controlada (2026-09-10)

Actualizacion de Fedora 44 de `kernel 7.1.13-200.fc44` a `7.2.4-200.fc44` (39 paquetes, reboot).
Sin ROCm ni DKMS: `amdgpu` va en el kernel, asi que no habia modulos fuera de arbol que recompilar.
Los argumentos `amd_iommu=off ttm.pages_limit=32505856` se heredan de `/etc/default/grub` y siguen
en `/proc/cmdline` tras arrancar. El 7.1.13 queda como entrada de arranque de reserva.

Misma orden exacta antes y despues: `bench-context.py --tokens 4000 32000 100000 --passes 3`,
`cache_prompt=False`, Flash-Next UD-IQ4_XS, llama.cpp `311d421`, servicio sin reiniciar entre pasadas.

| tokens de prompt | pp 7.1.13 | pp 7.2.4 | tg 7.1.13 | tg 7.2.4 |
|---|---|---|---|---|
| 3.065 | 308,7 | 309,1 (+0,1%) | 26,01 | 26,45 (+1,7%) |
| 24.041 | 345,8 | 345,5 (-0,1%) | 22,27 | 22,93 (+3,0%) |
| 74.993 | 238,5 | 236,1 (-1,0%) | 14,49 | 14,93 (+3,0%) |

Prefill plano: las tres diferencias caben en el ruido. Generacion arriba entre +1,7% y +3,0%, en la
misma direccion en los tres puntos, con dispersion intra-punto por debajo del 0,5%.

**Limitacion que invalida atribuir la mejora al kernel.** Todo el bloque 7.1.13 se midio antes del
reboot y todo el 7.2.4 despues: el orden A/B no se alterno. Un +3% consistente es igual de compatible
con un estado distinto de la maquina tras arrancar limpia (fragmentacion de memoria, termica, cache de
pagina) que con el kernel nuevo. Para atribuirlo habria que alternar arranques 7.1.13 / 7.2.4 desde la
entrada de GRUB de reserva y repetir la tanda en cada uno.

**Conclusion util.** El kernel nuevo no rompe nada: servicios `llama-flashnext` y `brush-server` suben
solos, GTT sigue en 126976M y VRAM en 1024M, y el rendimiento no ha bajado. Eso es lo que la medida
demuestra. La cifra de +3% queda registrada como observada, no como ganancia demostrada del kernel.

La forma de la curva no cambia: de 3.065 a 74.993 tokens el prefill cae un 24% y la generacion un 44%,
igual que antes de la actualizacion.

## H-021 — El instrumental daba falsos verdes: smoke-test que no fallaba y barrido de ubatch que movia dos variables (2026-09-10)

Origen: auditoria externa del repositorio fijada en el commit `5a7dd0a`. Tres de sus
objeciones sobre los scripts se comprobaron **ciertas leyendo el codigo y el proceso
en ejecucion**, no de oido. Se corrigen aqui.

### 1. `smoke-test.sh` aprobaba servidores rotos

La version anterior, ante un fallo, imprimia el error y **terminaba con codigo 0**.
Ademas comprobaba el resultado con `== *"391"*`, asi que `1391` pasaba, y si `content`
venia vacio caia a `reasoning_content`, de modo que el bucle de razonamiento de H-019
—donde la aplicacion cliente recibe **respuesta vacia**— contaba como aprobado.

Consecuencia real: el "smoke-test 391 correcto" que se anoto tras actualizar el kernel
**no demostraba** que el servidor respondiera bien.

Corregido: contrato explicito de salida (0 solo si todo pasa), comparacion de digitos
exacta (`digitos == ["391"]`), y `content` vacio es fallo con mensaje distinto segun
haya o no razonamiento. Verificado con cinco escenarios:

| escenario | exit esperado | exit obtenido |
|---|---|---|
| M5 sano | 0 | 0 |
| servidor inexistente | 1 | 1 |
| clave invalida | 1 | 1 |
| servidor que devuelve `1391` | 1 | 1 |
| `content` vacio + razonamiento (caso H-019) | 1 | 1 |

Los dos ultimos con un servidor HTTP de mentira, para provocar el fallo a voluntad.

### 2. `bench-ubatch.py` no aislaba ubatch, y podia dejar la produccion tocada

Dos defectos independientes:

- `set_ubatch()` aplicaba **el mismo valor** a `--batch-size` y `--ubatch-size` con dos
  `re.sub`. El barrido movia las dos variables a la vez: sus resultados no pueden
  atribuirse a ubatch.
- Editaba **la unidad productiva en sitio**, sin copia previa ni bloque de restauracion.
  Si moria a mitad, el servicio se quedaba con la configuracion del ultimo punto.

Reescrito: genera una unidad de pruebas aparte (`llama-flashnext-bench`, puerto 8081,
`Restart=no`), la productiva se **lee pero nunca se escribe**, `--batch-size` se fija
con `--batch` y solo se mueve `--ubatch-size`, y la limpieza y el rearranque de la
productiva van en un `finally`. Verificado en seco que para ubatch 512/1024/2048 el
`--batch-size` permanece en 4096.

### 3. La clave de la API estaba en la linea de comandos

`--api-key <clave>` se veia en `/proc/<pid>/cmdline`, legible por cualquier usuario
local. Migrado a `--api-key-file /etc/llama-server/api-keys.txt`.

Tropiezo durante el cambio, que se documenta porque es la trampa util: el fichero se
creo con el directorio `/etc/llama-server` en `700 root:root`, y el servicio corre como
`<usuario>` -> `failed to open file`, servicio en bucle de reinicio ~2 minutos. Arreglo:
`root:<usuario>` y `750` en el directorio, `600 <usuario>:<usuario>` en el fichero. Comprobado
despues: `argv` ya solo contiene `--api-key-file`, cero procesos con la clave en la
linea de comandos, y la autenticacion sigue devolviendo 401 sin clave y con clave falsa.

Leccion: al mover un secreto a un fichero, comprobar los permisos **del directorio**
que lo contiene con el usuario del servicio (`sudo -u <usuario> cat ...`), no solo los
del fichero.

## H-022 — Con `batch` fijo, la ventaja de `ubatch 2048` sobre 1024 desaparece: H-011 estaba contaminado (2026-09-10)

**Estado:** confirmado · primer barrido hecho con el instrumental corregido de H-021
(unidad de pruebas aparte, `--batch-size` fijo, produccion solo leida).

H-011 publicó que `ubatch 2048` era el óptimo, un **+2,8%** sobre 1024. Ese barrido usaba
el `bench-ubatch.py` viejo, que aplicaba **el mismo valor a `--batch-size` y a
`--ubatch-size`**. Es decir: el punto "1024" era en realidad *batch 1024 + ubatch 1024*, y
el punto "2048" era *batch 2048 + ubatch 2048*. No comparaba ubatch, comparaba dos
configuraciones enteras.

Repetido con `--batch-size 4096` fijo en los dos puntos, prompt real de 30.018 tokens,
2 pasadas, servicio reiniciado entre puntos:

| ubatch | batch | pp (t/s) | tg (t/s) |
|---:|---:|---:|---:|
| **1.024** | 4.096 | **350,5** | 22,20 |
| 2.048 | 4.096 | 346,5 | 22,08 |

El orden **se invierte**: 1024 sale 1,15% por encima de 2048, cuando lo publicado decía
que 2048 ganaba por 2,8%.

**Interpretación honesta, que es la que toca:** la separación (1,15%) es apenas el doble
de la dispersión entre pasadas del mismo punto (0,57%), con solo 2 pasadas. Eso **no
alcanza** para proclamar que 1024 sea mejor. La conclusión defendible es que **a `batch`
igual, 1024 y 2048 rinden lo mismo dentro del ruido**, y que el `+2,8%` de H-011 era un
artefacto de mover `batch` a la vez — atribuible al `batch`, no al `ubatch`.

Consecuencias:

- Se corrige la recomendación de `docs/servicio-systemd.md`: `ubatch 2048` se mantiene en
  producción **por continuidad y porque está medido en ese estado**, no porque sea mejor
  que 1024. Quien necesite margen de memoria puede bajar a 1024 sin coste medible.
- La tabla de H-011 queda **marcada como contaminada**, no borrada (metodología del
  laboratorio). Sus tres puntos no son comparables entre sí.
- Sigue en pie de H-011 lo único que no depende de la comparación: `ubatch 4096` **no
  arranca** con `lazy off` (OOM en carga).
- Pendiente: rehacer el punto 512 con `batch` fijo para completar la curva limpia.

**Lo que este hallazgo demuestra de fondo:** el defecto del instrumental no era teórico.
Invalidó una recomendación publicada de configuración. La auditoría externa acertó al
señalarlo, y acertó en el orden: primero el instrumental, después las optimizaciones.

## H-023 — El verificador ejecutaba codigo del LLM sin aislar, y "compila" no era "funciona" (2026-09-10)

**Que estaba mal.** Dos cosas, y la primera es de seguridad:

1. `verifica-codigo.py` cogia el bloque de codigo que devolvia el modelo y lo ejecutaba **con
   mi usuario, mi red, mi HOME y mis claves**. Un `rm -rf ~`, un `curl` a un servidor ajeno o
   una lectura de `~/.secrets/` habrian corrido sin obstaculo. No paso nada, pero eso es
   suerte, no diseno.
2. El veredicto era binario y enganaba: rustc compilaba con `--crate-type lib`, asi que una
   funcion con la logica invertida **aprobaba igual**. "8 de 9 compilan" no significaba que
   8 de 9 funcionaran.

**Que se ha hecho.** Cada verificacion corre ahora bajo `systemd-run` con usuario efimero
(`DynamicUser=yes`), sin red (`PrivateNetwork=yes`), sin HOME (`ProtectHome=yes`), sistema en
solo lectura (`ProtectSystem=strict`), `MemoryMax=2G`, `TasksMax=256` y `RuntimeMaxSec`. Y el
veredicto pasa a tener tres estados: **NO COMPILA / COMPILA PERO FALLA / PASA LAS PRUEBAS**,
con aserciones derivadas del enunciado de cada prompt.

**El sandbox se comprueba antes de usarlo.** El script no se fia de su propia configuracion:
al arrancar intenta salir a la red, leer `~/.secrets/m5-llama-api.key` y escribir en `/usr`.
Si alguna de las tres cosas **funciona**, aborta y se niega a ejecutar codigo del modelo.

| comprobacion | resultado |
|---|---|
| `getent hosts github.com` | falla (sin red) |
| `cat ~/.secrets/m5-llama-api.key` | Permission denied |
| `touch /usr/PWNED` | Read-only file system |
| usuario efectivo | `run-u402` (efimero, no `<usuario>`) |

**Validado con sabotaje deliberado.** Para comprobar que el banco de pruebas detecta logica
mala (y no solo errores de sintaxis), altere tres respuestas buenas: el Rust devolviendo
`Some(42)` fijo, el Python ordenando **ascendente** en vez de descendente, y el SQL cambiado
por `SELECT 1`. Las tres compilan sin una queja. Resultado: **las tres cayeron en COMPILA PERO
FALLA**, y las respuestas reales sin tocar dan PASA LAS PRUEBAS. Con el verificador viejo las
tres habrian aprobado.

**Trampas encontradas por el camino** (las tres costaron tiempo, van aqui para no repetirlas):

- `DynamicUser=yes` **implica `PrivateTmp`**, asi que un directorio de trabajo en `/tmp` no
  existe dentro del sandbox: todo fallaba con `226/NAMESPACE`. El area de trabajo va en
  `/var/lib/verif-sandbox`.
- `ProtectHome=yes` vacia `/home`, y eso **anula cualquier `BindReadOnlyPaths` cuyo origen
  este en `/home`** (`rc=203`, ejecutable no encontrado). Las toolchains viven en el HOME
  (`~/.cargo`, `~/.nvm`, `node_modules`), asi que se montan ro **en el host** hacia `/opt/tc`,
  fuera de `/home`. Evita copiar 3 GB.
- El `python3` del venv de Hermes enlaza a librerias del HOME: dentro del sandbox se usa
  `/usr/bin/python3`. `bwrap` no era opcion en este equipo: AppArmor tiene
  `apparmor_restrict_unprivileged_userns=1` y los namespaces sin privilegio estan cerrados
  (`setting up uid map: Permission denied`).

**Resultado sobre las respuestas reales de Flash-Next (bateria v2):** 3 PASA LAS PRUEBAS,
1 COMPILA (sin banco de pruebas), 0 fallos, y C1/C3 salen SIN RESPUESTA — que son exactamente
los dos casos de `content` vacio de [H-019](#h-019). Coherente con lo ya sabido.

**Consecuencia para las cifras publicadas:** la frase "8 de 9 bloques de codigo compilan de
verdad" queda **degradada a "compilan"**, que es lo unico que aquella medicion demostraba. Lo
que ahora se puede afirmar sobre ejecucion real es solo lo de la tabla de arriba.

## H-024 — El banco de pruebas daba por buenas respuestas invalidas y salia 0 siempre (2026-09-10)

**Estado:** corregido y verificado con 52 pruebas automaticas · origen: auditoria externa
del corte `ebfa66e`, reproducida punto por punto en la maquina.

El instrumental tenia cinco defectos que hacian que **un fallo se registrase como exito**.
Ninguno era teorico: todos se reprodujeron antes de arreglarlos.

| Defecto | Sintoma reproducido |
|---|---|
| `espera_salud(puerto)` ignoraba el servicio consultado | Consultaba siempre `is-active llama-flashnext-bench`, incluso al restaurar produccion en el 8080. La restauracion podia darse por buena sin comprobar nada. |
| `mide()` no validaba la respuesta | Un cuerpo `{}` devolvia `(0, 0, 0)` sin excepcion y el llamador lo etiquetaba `ok`: una medida de **0 t/s** entraba en la tabla como valida. |
| Smoke test extraia digitos | `-391`, `No es 391`, `391%` y `391 unidades` **pasaban** como CORRECTO. Solo acertaba rechazando `1391`. |
| `AUTH` con el literal `***` | La cabecera enviaba `Bearer ***` en vez de la clave: contra un servidor con autenticacion, el smoke test fallaba siempre por un motivo falso. |
| Codigos de salida | Los tres scripts salian `0` con los fallos meramente impresos. `verifica-codigo.py` hacia `sys.exit(main())` con `main()` devolviendo `None`. Cualquier automatizacion los daba por verdes. |

**Arreglos.** `scripts/validacion.py` centraliza los contratos, y son **distintos por tipo
de prueba** — esto es un matiz de la auditoria que merece constancia: exigir
`finish_reason: "stop"` universalmente seria otro error, porque en una medicion con
`max_tokens` fijado la finalizacion por limite es el comportamiento correcto. La tabla de
contratos esta en [`metodologia.md`](metodologia.md). Ademas se separa **fallo del modelo**
de **error del banco**: un timeout, un sandbox que no arranca o un compilador ausente ya no
se cuentan como "NO COMPILA" (salida `3`, distinta del `2` de fallo del modelo).

**Reproducibilidad.** Se anaden calentamiento explicito registrado y descartado, JSONL
crudo por peticion (`warmup: true/false`), resumenes recalculables desde ese registro, y
[`../benchmarks/bateria-publica.json`](../benchmarks/bateria-publica.json), que sustituye a
la bateria que vivia en `private/` (en `.gitignore`) y hacia las pruebas irrepetibles desde
fuera. Datos sinteticos, sin claves ni informacion interna.

**Como se demuestra.** `tests/` levanta un servidor HTTP falso que imita a `llama-server` y
ejecuta los scripts **como procesos**, comprobando el codigo de salida ante `{}`, cuerpo sin
`timings`, contenido vacio con razonamiento, `-391`, `No es 391`, finalizacion por limite,
cuerpo no-JSON, error 500, salud mala y servidor sin autenticacion. 52 pruebas, todas en
verde. Los errores de la auditoria ahora **fallan como deben**.

Dos fallos los encontro la propia bateria mientras se escribia: el literal `Bearer ***` y
un `esperado` mal calculado en un prompt de razonamiento. Es el argumento a favor de probar
el instrumento antes de volver a medir con el.

**Pendiente, deliberadamente sin hacer:** no se ha lanzado la campana de `ubatch`
512/1024/2048 con 5 pasadas. El orden acordado es instrumento primero; mezclar los arreglos
con cambios de kernel, modelo, compilacion o parametros de produccion invalidaria la
comparacion.

---

## H-025 — Segunda auditoria: los contratos no cerraban los caminos que anunciaban

**Fecha:** 2026-09-10 · **Corte auditado:** `2ddf311` · **Estado:** corregido, 95 pruebas
automaticas (37 de ellas fallan contra `2ddf311` y pasan aqui)

La correccion de H-024 fue real pero incompleta: las 52 pruebas cubrian las regresiones
conocidas y no tocaban el verificador de codigo ni los errores de la aguja, asi que podian
estar **todas verdes conviviendo con aprobados falsos**. Una segunda revision externa
encontro 19 observaciones. Se reprodujeron todas antes de tocar nada. Lo que fallaba:

| Hallazgo | Que pasaba |
|---|---|
| Calentamiento fallido oculto | En `bench-ubatch.py` la excepcion solo se propagaba si la peticion fallida **no** era el calentamiento. Calentamiento roto + medidas buenas = punto `ok` y salida `0`, con el error visible solo en el JSONL. Nunca se pudo garantizar que las medidas fueran calientes. |
| Salud a medias | `espera_salud()` devolvia `True` en cuanto obtenia HTTP 200 y solo consultaba systemd si la peticion **fallaba**. Un endpoint sano daba `True` sin consultar ni una vez la unidad, que podia estar `failed`: confundia "algo responde en el puerto" con "he restaurado este servicio". |
| Contrato "exacto" no exacto | `if fin and fin != "stop"` deja pasar la **ausencia** de `finish_reason`, y `rstrip(".")` aceptaba `391.` y `391...` mientras la metodologia prometia `content.strip()` identico. Una prueba propia incluso codificaba el comportamiento permisivo. |
| Metricas imposibles | Se comprobaba el tipo numerico pero no finitud ni coherencia: pasaban `inf`, `NaN`, velocidades negativas o de cero, y recuentos no enteros o negativos. |
| `--needle` aprobaba prueba fallida | El resultado de la aguja no influia en el codigo de salida, que dependia solo de las medidas de rendimiento; y la aguja pasaba por el contrato de *generacion medida*, que admite `length` — justo el caso en que el modelo **no** ha llegado a decir la clave. La peticion fallida de aguja tampoco quedaba en el JSONL. |
| TypeScript con error de tipos aprobado | `tsc` salia con codigo 2 por un `TS2322` real, pero como `noEmitOnError` esta **desactivado por defecto**, emitia el `.js`; el verificador comprobaba que el `.js` existiera, lo ejecutaba, las aserciones pasaban y el veredicto era `PASA LAS PRUEBAS`. |
| SQL validado por subcadena | Se buscaba que la salida *contuviera* ciertos numeros, asi que `SELECT '2024 2025 2026 84000' AS basura;` aprobaba sin consultar una tabla. |
| Esperado incorrecto en la bateria | En `P-COD-SQL` el enunciado pide hornos con **mas de 2** lecturas (solo H1), el comentario `_por_que` lo explicaba bien, y `esperado_filas` incluia H2. Un esperado mal habria penalizado al modelo que respondiera bien. |
| Bateria publicada pero no conectada | `bench-calidad.py` y `verifica-codigo.py` seguian leyendo `private/prompts.json`, y este ultimo **al importar el modulo**: en una copia limpia del repo, `--help` reventaba con `FileNotFoundError`. Enunciados publicos si; flujo reproducible, no. |
| Fallo del banco como veredicto | Un `203/EXEC` (systemd no llego a ejecutar el binario) se contaba como `NO COMPILA`, sin haber compilado nada. |
| Aislamiento "verificado" sin verificar | En la autocomprobacion del sandbox, si los comandos de diagnostico **no arrancaban**, sus codigos distintos de cero se leian como "sin red", "secreto inaccesible" y "escritura protegida": una comprobacion que no pudo ejecutarse certificaba seguridad. |
| Campana de calidad siempre verde | `bench-calidad.py` salia `0` aunque las N peticiones fallaran con HTTP 500. |

**Arreglos.** El calentamiento tiene que completarse antes de contabilizar medidas
(reintento limitado, explicito y registrado; si no, se aborta el punto con salida propia).
`espera_salud()` exige **unidad activa Y endpoint sano**, las dos condiciones que anuncia.
`validacion.py` gana un contrato de **recuperacion** para la aguja, separado del de
generacion medida, que distingue "cito la clave en prosa" (fallo de formato) de "no la
recupero" (no leyo la ventana); y valida finitud, plausibilidad y recuentos enteros. Las
fases van marcadas en el JSONL (`calentamiento` / `medida` / `needle`) para que al recalcular
una peticion de recuperacion no se mezcle con el rendimiento. `tsc` se invoca con
`--noEmitOnError` y se respeta su codigo de salida. SQL compara **filas y valores**, nunca
subcadenas, con el esquema viajando en el caso. `carga_bateria()` es un cargador comun con
`--bateria`, la bateria publica es origen de primera clase y `--help` funciona sin
`private/`. Un fallo del lanzador levanta `ErrorBanco` en las dos ramas (con y sin sandbox),
y una herramienta ausente tambien: no son veredictos. La autocomprobacion del sandbox
devuelve **tres estados** y el inconcluso aborta en vez de aprobar.

**Que NO se ha hecho.** No se ha lanzado la campana de rendimiento, ni se han tocado
kernel, modelos, compilacion ni parametros de produccion. El servicio `llama-flashnext`
del M5 no se ha reiniciado. El orden sigue siendo el acordado: primero el instrumento.

**Limites de esta ronda, dichos claros.** Las operaciones de systemd de las pruebas estan
**simuladas**: no se ha certificado el aislamiento real en el M5, solo que la comprobacion
ya no aprueba lo que no pudo comprobar. TypeScript, Node y SQLite se ejercitan con las
herramientas reales del equipo de trabajo, no con las del M5. Que 37 pruebas nuevas fallen
contra `2ddf311` demuestra que detectan estos fallos concretos; no demuestra que no queden
otros.

## H-026 — El banco suspendia codigo correcto y contaba mal los fallos

**Fecha:** 2026-09-10 · **Corte auditado:** `9716a2a` · **Estado:** corregido

Tercera revision externa. Los tres bloqueos del barrido de ubatch (calentamiento
obligatorio, salud conjunta, validacion de metricas) quedaron confirmados como
corregidos y el piloto supervisado autorizado. Quedaban cuatro defectos en dos
zonas distintas, ninguna de ellas en el camino del barrido.

### A. La bateria publica y el verificador no hablaban el mismo protocolo

Las pruebas de `P-COD-PY` y `P-COD-TS` terminaban con `print('ok')` /
`console.log('ok')`, pero `v_python()` y `v_node()` exigen `PRUEBAS-OK` en la
salida para aprobar. Consecuencia: **una solucion correcta se puntuaba como
COMPILA PERO FALLA**. Reproducido ejecutando implementaciones correctas de
`media_movil` y `agrupaPor`: ambas terminan sus aserciones y aun asi suspenden.

El fallo es de coherencia interna, no de criterio: el marcador se unifico en
`PRUEBAS-OK` en la bateria publica. **No se elimino la comprobacion del
marcador**: salir con codigo 0 no acredita que las aserciones se ejecutaran (un
fichero de pruebas vacio tambien sale 0).

Alcance real: la tabla `PRUEBAS` que usan los casos privados (C1, C4, C5, C6) ya
emitia el marcador correcto, asi que **las puntuaciones de modelos ya publicadas
no estan contaminadas**; el desajuste estaba solo en la copia publica.

Por que se colo: la prueba desde copia limpia solo cubria SQL. Una prueba por
lenguaje que ademas comprueba las dos mitades (la solucion buena aprueba **y** la
mala suspende) lo habria detectado. Ahora existe.

### B. El JSONL del barrido de contexto no era uno a uno con las peticiones

**B1 — doble escritura.** `measure()` anotaba el fallo y lo propagaba; el
`except` del bucle escribia otra fila con el mismo error, ademas sin `fase`. Una
peticion producia dos registros: calcular la tasa de fallos contando filas la
inflaba al doble. Corregido dejando la escritura en un solo nivel (`anota`). Se
aniade una prueba estructural: `jsonl.write` debe aparecer **una sola vez** en el
fichero, para que la duplicacion no vuelva por otro camino.

**B2 — timeout sin registrar.** `measure()` tipaba `HTTPError` y `URLError`, pero
un `TimeoutError` directo (lo lanza el socket, no urllib) escapaba del `except`
que registra: la peticion fallida desaparecia del JSONL. Ahora se convierte en
`ErrorInfraestructura` y se registra por el mismo camino, conservando duracion,
fase e identificador. Un timeout es fallo de infraestructura, nunca del modelo.

### Verificacion

10 pruebas nuevas (105 en total). Contrastadas contra `9716a2a`: **8 fallan con
el codigo viejo** y pasan con los arreglos. Las de codigo se ejecutan con `tsc`,
`node` y `sqlite3` reales.

### Limitaciones que siguen en pie

Las operaciones de systemd de las pruebas siguen **simuladas**: el aislamiento
real y el ciclo parada/arranque/restauracion del M5 solo se pueden certificar
ejecutando el piloto. No hay CI en GitHub Actions para estos commits, asi que los
resultados son locales y reproducibles, pero no visibles como ejecucion publica.

### H-026b — Tres ajustes tras el informe de cierre de `fe2817f`

**Fecha:** 2026-09-10 · **Estado:** corregido · Ninguno bloquea el piloto.

1. **Dependencia falsa de Node.** `test_python_bueno_aprueba_y_malo_suspende`
   llevaba `@unittest.skipUnless(TIENE_NODE)`. En un equipo con Python y sin Node
   la prueba se omitia sin motivo. Decorador retirado.

2. **La comprobacion textual no es garantia.** Contar que `jsonl.write` aparece
   una vez no impide que esa funcion se invoque dos veces por peticion. Se aniade
   `test_cada_peticion_correcta_deja_una_sola_fila`, que cuenta filas contra
   peticiones reales (1 calentamiento + 3 pasadas) y exige que no haya dos filas
   con la misma `(fase, pasada)`. La textual se conserva **degradada a
   complementaria**, con el limite escrito en su docstring.
   Para poder distinguir filas hizo falta registrar el indice de pasada: el JSONL
   ahora lleva `pasada`, que ademas es necesario para el barrido.

3. **Defecto propio: la suite ocultaba pruebas.** Al ir aniadiendo clases al
   final de los ficheros con `>>`, el bloque `if __name__ == "__main__"` quedo a
   MITAD de `tests/test_extremo_a_extremo.py` y de `tests/test_verificador.py`.
   Ejecutar el fichero directamente corria **14 de 25** pruebas y salia `OK`: un
   falso verde del mismo tipo que los que persigue este banco. Solo se detecto
   porque `discover` y la ejecucion directa daban numeros distintos. Bloques
   unificados al final y `LaSuiteNoPuedeOcultarPruebas` comprueba que en cada
   fichero hay exactamente un bloque `__main__` y que no queda codigo despues.

107 pruebas. Las dos nuevas fallan contra `fe2817f` y pasan con el arreglo.

**Sobre el alcance de las puntuaciones**, se adopta la redaccion del auditor por
ser mas precisa que la propia: *las puntuaciones obtenidas mediante las rutas
heredadas correctas no estan afectadas por este desajuste de marcadores de la
bateria publica*. No se ha reevaluado el historico, asi que no se certifica que
esten libres de cualquier otro problema. Matiz correcto del auditor: **C6 no usa
el marcador** `PRUEBAS-OK`, se valida comparando los resultados de la consulta
SQL; los que si lo usan son C1, C4 y C5.

### H-026c — Etiquetas de la ejecucion diferencial: la cifra "10" era imprecisa

**Fecha:** 2026-09-10 · Sin cambio de codigo. Correccion de una afirmacion propia.

El revisor objeta que *"diez pruebas no satisfactorias no equivalen a diez
defectos independientes"* y que la cifra debe quedar respaldada por el registro
de ejecucion. Tiene razon en lo primero y **la cifra que comunique era
imprecisa**. Ejecucion diferencial completa, registro en
`evidencias/diferencial-9716a2a.txt`:

| Magnitud | Valor |
|---|---|
| Pruebas ejecutadas | 107 |
| Lineas `FAIL`/`ERROR` | 9 |
| Metodos de prueba distintos | 8 |
| `subTest` (un metodo, varios `id`) | 1 (`P-COD-PY`, `P-COD-TS`) |
| Clases afectadas | 3 |
| Defectos raiz | 6 (4 de H-026 + 2 de H-026b) |

De donde salio el 10: aquella pasada era una **seleccion de clases**, no
`discover`, y en ella tambien fallaba `test_el_bloque_main_va_al_final_y_solo_una_vez`.
Falla contra los ficheros de prueba ANTIGUOS, pero en el diferencial se copian
los ficheros de prueba NUEVOS al worktree, asi que sus bloques `main` ya estan
al final y la guardia pasa. El defecto es real; no pertenece a esta comparacion.
La magnitud correcta y comparable es **8 metodos distintos sobre 6 defectos
raiz**, y ninguna de las tres cifras (4, 8, 10) mide lo mismo.

**Comprobacion adicional a raiz del registro:** el volcado contiene lineas
`llama-flashnext en estado 'failed'`, que asustan al leerlas. Son **valores
inyectados** por los dobles de prueba: `test_instrumental` sustituye `bench.sh`
en `setUp` y lo restaura en `tearDown`, para ejercitar la espera de salud.
Verificado dos veces: (1) produccion en el M5 seguia `active` con
`ActiveEnterTimestamp` anterior a la ejecucion; (2) con las 107 pruebas
ejecutadas bajo un `PATH` **sin** `systemctl`, no aparece ningun
`systemctl: not found`, luego ninguna prueba invoca al systemd real.
Aun asi, ese texto en un registro es una trampa de lectura para quien audite.

### H-027 — Piloto supervisado de ubatch: el procedimiento funciona; dos defectos propios

**Fecha:** 2026-09-10 · Autorizado por el propietario. Un punto, ubatch 1024,
calentamiento separado y dos medidas. Evidencias en `evidencias/piloto-ubatch/`.

**Resultado del procedimiento (que es lo que se validaba):** correcto de punta a
punta. Secuencia observada desde fuera, por sondeo cada 20 s: produccion
`inactive` + banco `active` durante la medida; a las 21:38:37 CEST produccion
`active` y banco `inactive`; unidad del banco eliminada de
`/etc/systemd/system`; sin residuos. Duracion real ~8 min (4 min 42 s de banco,
48,1 GB de pico segun systemd).

Cuatro comprobaciones de restauracion, mas dos añadidas:

| Comprobacion | Resultado |
|---|---|
| Unidad activa | `active` + `enabled` |
| Endpoint sano | `/health` 200 |
| Modelo esperado | `qwen3.8-flash-next` |
| Smoke autenticado | responde `OK` |
| Sin clave (control negativo) | 401, como debe |
| Unidad productiva intacta | `mtime` 16:29:37, cinco horas ANTES del piloto |

**Defecto 1 — el piloto no midio el batch de referencia.** Se lanzo con
`--batch 2048`, pero produccion corre `--batch-size 4096 --ubatch-size 2048`.
Se pidio expresamente "conservar el batch de referencia" y no se hizo: el valor
se escribio a mano en vez de leerlo de la unidad. Consecuencia: **las cifras de
este piloto no son comparables con la linea base de produccion** y no deben
entrar en ninguna tabla de rendimiento. No invalida la validacion del
procedimiento, que era el objetivo. Correccion pendiente: que el script LEA
`--batch-size` de la unidad productiva y falle si no se le pasa un valor
coherente, en lugar de aceptar cualquier numero.

**Defecto 2 — `pasada` no llego a `bench-ubatch.py`.** H-026b añadio el indice
de pasada al JSONL de `bench-context.py`; `bench-ubatch.py` distingue las filas
por `fase` y `ts` pero **no** por indice. Con dos medidas aun se distinguen; con
cinco por punto en la campaña, no. Hay que portar el campo antes del barrido.

**Cifras obtenidas** (validas solo como prueba de que el banco mide algo
estable, NO como comparacion): prompt_n 30.018, pp 348,8 y 347,8 t/s (media
348,3; dispersion 0,30 %), tg 22,10 y 22,10 t/s. Sin conclusion de rendimiento:
un solo punto y con el batch equivocado.

**Nota de metodo:** `pgrep -f "bench-ubatch.py"` lanzado por SSH se encuentra a
si mismo en su propia linea de comando y devuelve "corre" indefinidamente. Se
uso `pgrep -af "[b]ench-ubatch"`. Vigilar procesos remotos asi da falsos vivos.

### H-028 — Repeticion del punto ubatch=1024 con el batch productivo

**Fecha:** 2026-09-10 · Instrumental: `9cc65af` · Autorizado por el propietario

Repeticion del piloto de H-027 con el defecto ya corregido: `--batch` omitido,
leido de la unidad productiva. El log lo confirma en la maquina real:
`[i] batch FIJO en 4096 (leido de la unidad productiva)`.

**Medidas** (ubatch=1024, batch=4096, prompt_n=30.018, 1 calentamiento descartado + 2 medidas):

| pasada | pp t/s | tg t/s |
|---|---|---|
| 1 | 349,4 | 22,07 |
| 2 | 348,8 | 22,07 |
| media | **349,1** | **22,07** |

Dispersion de pp: 0,18 %. Las tres filas traen `pasada`, `batch_ref=4096` y
`comparable_con_produccion=true`.

**Lo que NO se puede concluir.** El punto medido con el batch equivocado
(2048) dio 348,3 pp; con el batch productivo (4096) da 349,1. La diferencia
es 0,23 %, por debajo de la dispersion entre pasadas del mismo punto. Caben
dos explicaciones y este dato no distingue entre ellas:

1. con ubatch fijo, `--batch-size` apenas influye en este modelo y longitud de
   prompt, porque el troceado real lo gobierna el ubatch;
2. el `--batch-size` de la unidad de banco no llego a surtir efecto.

La hipotesis 2 no queda descartada por la sustitucion en la unidad: el
barrido verifica que el texto contiene el valor pedido, no que el servidor lo
aplique. Pendiente de comprobar leyendo el parametro efectivo del propio
servidor (log de arranque o `/props`) antes de cualquier campaña. Hasta
entonces, **no se afirma nada sobre el efecto del batch**.

Sigue en pie lo dicho en H-027: un punto no es una campaña y estas cifras no
se comparan con las de `llama-bench` (pp512/tg128, contexto corto).

**Restauracion: 7/7.** Unidad `active` y `enabled`; unidad de banco eliminada
sin residuos; unidad productiva intacta (mtime 16:29, previo al piloto);
`/health` 200; modelo `qwen3.8-flash-next`; smoke autenticado con respuesta;
peticion sin clave rechazada con 401.

**Anomalia menor anotada:** el smoke pidio "di OK" y el modelo respondio en
portugues ("Tudo bem!...") con `max_tokens=8`. Servicio sano; es deriva del
modelo con presupuesto de tokens minimo, no fallo de infraestructura. El smoke
deberia comprobar que hay respuesta no vacia, no una cadena concreta.

**Metodo, tercera vez que muerde:** `pgrep -c "[b]ench-ubatch"` volvio a dar un
falso "terminado" (conto 0 con el proceso vivo, y en la misma pasada la salida
llego partida en dos lineas). La sonda fiable es
`pgrep -af "[b]ench-ubatch\.py" | wc -l`. Lanzar con
`nohup setsid ... < /dev/null &` si funciono: el ssh local volvio a cortarse a
los 180 s y el piloto sobrevivio, con toda la salida en `piloto2.log`.

### H-029 — La duda del batch, resuelta: los dos pilotos SI aplicaron su batch

**Fecha:** 2026-09-10 · Instrumental: sobre `0ee64c3`

H-028 dejo abierto si el `--batch-size` de la unidad de banco llegaba a
aplicarse. Resuelto leyendo el journal de los dos pilotos: el progreso de
`prompt processing` avanza **de 2048 en 2048** en el piloto 1 y **de 4096 en
4096** en el piloto 2. Los dos batches se aplicaron de verdad.

**Conclusion que ahora si se sostiene:** con ubatch fijo en 1024 y prompt de
30.018 tokens, pasar `--batch-size` de 2048 a 4096 no mueve el rendimiento
(348,3 vs 349,1 pp t/s, 0,23 %, por debajo de la dispersion entre pasadas).
El troceado que importa lo gobierna el ubatch. Sigue siendo **un punto**, no
una campaña: no se generaliza a otros ubatch ni a otras longitudes.

**Por que no se saca de `/props`:** llama-server no expone `n_batch` ahi
(verificado en el M5: solo `n_ctx`, `total_slots`, `model_*`). El journal es
la fuente disponible.

**Automatizado.** `batch_efectivo()` deduce el batch aplicado del paso entre
trozos y el barrido lo verifica en cada punto. Si no coincide con el pedido,
lo grita, lo acumula como incidencia de validez y **devuelve codigo 2**: un
punto medido con un batch que no se aplico ya no puede pasar por bueno.
Cuando el prompt es corto y no hay paso dominante devuelve `None` y no se
afirma nada, que es preferible a inventar una conclusion.

**Defecto propio cazado por las pruebas nuevas.** La primera version tomaba el
paso MINIMO, y el ultimo trozo es el resto del prompt (30.018 con batch 4096
deja 1346): habria marcado como "no comparable" un punto perfectamente valido.
Corregido a paso mas frecuente. Es el segundo caso en este repo en que la
prueba encuentra el fallo antes que la maquina, que es justo para lo que esta.

**Verificacion sobre datos reales, no simulados:** la funcion se ejecuto
contra los journals de las dos ventanas del M5 y devolvio 2048 y 4096
respectivamente, ambos coincidentes.

7 pruebas nuevas en `tests/test_batch_efectivo.py`, las 7 fallan contra
`0ee64c3`. Suite: **121 OK**.

### H-030 — La comprobacion de restauracion, como script versionado

**Fecha:** 2026-09-10 · `scripts/restauracion.sh`

Durante los pilotos, la comprobacion de "¿quedo produccion como estaba?" se
tecleaba a mano cada vez. Asi se colo un smoke que exigia la cadena literal
`OK` con `max_tokens=8`: el modelo respondio "Tudo bem!..." y parecio un fallo
del servicio cuando el servicio estaba sano.

**El criterio corregido:** el smoke de restauracion exige **respuesta no vacia
con finalizacion normal**, no una cadena concreta. Verificar la correccion del
contenido es trabajo de `smoke-test.sh`, que da presupuesto de tokens
suficiente; mezclar ambas cosas producia falsos rojos, y una comprobacion que
da falsos rojos acaba ignorandose, que es peor que no tenerla.

Ocho comprobaciones: unidad activa, unidad habilitada, unidad de banco
eliminada, sin fichero de unidad residual, `/health` 200, modelo esperado,
smoke autenticado, y como **control negativo** que sin clave devuelva 401.

**Verificado contra el M5 real:** 8/8 y codigo 0 sobre produccion sana (el
modelo respondio "Si", que con el criterio viejo habria sido rojo). Controles
negativos: con una unidad inexistente da 2 fallos y codigo 1; con un puerto
muerto, 4 fallos. Detecta lo que debe detectar.

### H-031 — Campana nocturna desatendida: build, especulacion, DPM y cache-ram con umbrales fijados antes de medir

**Fecha:** 2026-09-11 · `scripts/campana-nocturna.py` · evidencias en `evidencias/campana-20260910/`

Cuatro palancas medidas en una sola pasada desatendida de 25,6 min, con
produccion parada, cada configuracion como proceso hijo en el puerto 8081 y
la unidad productiva rearrancada en `finally` (gane quien gane). Los umbrales
de adopcion se escribieron en la cabecera del script ANTES de lanzar; la
vision (`--mmproj`) se mantuvo cargada en todas las configuraciones porque es
requisito de uso, no variable.

**F1 · build 311d421 vs df03399** (13 commits, 3 Vulkan: fusion topk_moe
#28422, matrices M pequena #28457, copias async). Alternado A,B,A,B, 6 pasadas
cortas + 2 largas por lado, `prompt_n` real 2.294 y 18.038:

| build | pp 2,3k | tg 2,3k | pp 18k | tg 18k |
|---|---|---|---|---|
| 311d421 | 330,8 | 26,74 | 360,5 | 23,85 |
| df03399 | 335,4 | 26,86 | 361,8 | 23,97 |

+1,4 % prefill, +0,4 % decode: **dentro de la dispersion** (las pasadas de
una misma build van de 331 a 345). Los tres commits Vulkan no mueven la aguja
en este modelo con RADV. Se adopta igual porque el umbral era "no empeora"
(motivo: ir al dia con upstream, no rendimiento).

**F2 · especulacion sin pesos extra.** `--spec-type draft-mtp` **no arranca**:
`context type MTP requested but model doesn't contain MTP layers`. El GGUF
UD-IQ4_XS de Unsloth **no lleva la cabeza MTP** (o llama.cpp aun no la lee
para Qwen3.8-Next): la conclusion de H-020 "Flash-Next tiene cabeza MTP" sale
de la ficha, no del fichero, y aqui se cae. `ngram-simple` arranca y da lo
esperado de un metodo sin modelo: acceptance 29,6 % solo en codigo (26,31 vs
27,65 t/s del control = **peor**, porque cada borrador rechazado cuesta un
paso de verificacion), 0 % en prosa/json/creativo (identico al control).
Ganancia prosa+codigo 0,976x → no adoptable.

**Lo que este resultado SI dice sobre MTP, con precision** (corregido, la
redaccion anterior daba a entender que la via estaba cerrada): MTP embebido no
disponible en el GGUF/build productivo. Unsloth publica cabezas sidecar en
`MTP/` (shared-Q8_0 = 2,79 GB); requieren una rama con soporte qwen4exp-MTP
(PR #28243, abierta y draft) y **no han sido evaluadas aqui**. Lo medido es
que el fichero que tenemos cargado no las lleva, no que el modelo no las
tenga.

**Y sobre el techo:** la ruta no especulativa se estabiliza en ~27 t/s y
parece limitada por ancho de banda. **No es el techo de throughput efectivo:**
la especulacion amortiza varias salidas por lectura de pesos, asi que un
borrador que acepte de verdad rompe ese ~27 t/s en lugar de rozarlo. El
`0,976x` de `ngram-simple` mide un borrador malo, no un limite fisico.

**F3 · DPM `auto` vs `high`** (3 peticiones cortas tras 45 s de reposo, ciclo
auto→high→auto): prompt_ms 820 / 816 / 821. Idle 6,6 W → 14,4 W (+7,8 W a
cambio de nada). Enunciado con el alcance que tiene: **no se detecto
penalizacion de prompt_ms atribuible al escalado DPM tras 45 s de reposo en
este ensayo.** No es "el escalado no existe": es que a escala de una peticion
y con este reposo no se vio, y por eso no se adopta (se pagaria la potencia
sin contrapartida medida).

**F4 · aplicado:** rebuild del arbol productivo a df03399 (restorecon
incluido) y `--cache-ram 4096 → 12288`. Smoke: respuesta no vacia con
`finish_reason=stop` ('391' a 17·23), control negativo 401, `/props`
`modalities.vision=true`. Produccion final: pp 336,2 · tg 26,86.

**cache-ram, dicho como toca:** unica palanca de capacidad adoptada; **su
beneficio no esta cuantificado**. Provisional hasta H-032 (issue #27148 y fix
#27624 abiertos). Los 17 GB libres medidos y las "~4 conversaciones de 33k en
cache en vez de 1" son aritmetica de capacidad, no una medida de ganancia. Y
un aviso de metodo: la ausencia de lineas de prompt-cache en el journal **NO
prueba inactividad**; lo que se mide es `cache_n`, TTFT y memoria.

**Lecciones:**
- Una capacidad declarada en la ficha del modelo (MTP) hay que comprobarla
  contra el GGUF concreto antes de planear en torno a ella.
- El estimador de tokens del relleno (1,78 tok/palabra) se queda **24 % corto**
  con este tokenizador (2.294 reales vs 3.000 pedidos). No invalida la
  comparacion (todas las configuraciones reciben el mismo prompt y se registra
  `prompt_n`), pero las etiquetas "3k/24k" del plan eran falsas: usar siempre
  el `prompt_n` real en tablas.
- Con umbrales escritos de antemano, tres de cuatro palancas quedaron en "no"
  y el informe lo dice sin que nadie tenga que defender la noche de trabajo.

#### Fallos de ingenieria de la campana

Las medidas de arriba se sostienen. El **instrumento** que las tomo, no: una
auditoria externa encontro seis defectos, todos verificados en el codigo, y
tres de ellos habrian pasado inadvertidos precisamente porque la campana salio
bien. Corregidos en `fa7daf5` (instrumental) con pruebas en `449a8e3`.

| | Fallo | Por que importa | Donde se cierra |
|---|---|---|---|
| **A** | `restauracion.sh` l.48 leia la clave de `LLAMA_API_KEY=` en `/etc/llama-server/*.env`, pero la unidad arranca con `--api-key-file`. Coincidian por un `.env` residual. | El gate comprobaba el servicio con una credencial que el servicio no usa. Tras una rotacion daria falso rojo o **falso verde** segun que fichero se hubiera tocado. | `scripts/credencial.sh`: la credencial se deriva del `ExecStart` efectivo (`systemctl cat`) y viaja por el entorno; solo se imprime enmascarada. |
| **B** | `campana-nocturna.py::espera_prod` (l.433) devolvia True con `/health`=200 y consultaba `is-active` despues. | Cualquier proceso escuchando en el puerto daba verde a "produccion restaurada". `bench-ubatch.py::espera_salud` ya lo hacia bien: habia dos esperas y una estaba mal. | `scripts/salud.py::espera_servicio`, unica: unidad activa **y** `/health` 200 **y** modelo correcto en `/v1/models`. |
| **C** | `smoke_prod` (l.448) aceptaba contenido no vacio + `stop`; no comprobaba que 17×23 fuera `391`. | Gate de promocion insuficiente: un backend roto responde, pero mal (es el fallo de H-021 otra vez, en otro sitio). | Los gates son `restauracion.sh` (generico) + `smoke-test.sh` (exacto), llamados como procesos. El exacto fija ademas `enable_thinking:false`. |
| **D** | Al adoptar la build se compilo **encima** de `/models/llama.cpp`; el rollback restauraba solo la unidad. | La unidad restaurada seguia apuntando al mismo path, ya con el binario nuevo dentro. **Restaurar la unidad no es restaurar la build:** el rollback existia sobre el papel. | `scripts/builds.sh`: build por sha en `/models/llama-builds/<sha>/`, promocion por symlink y `volver`. El runner revierte las dos cosas. |
| **E** | Script de un solo uso: worktree reutilizado sin comprobar a que apuntaba, `bak-campana-20260910` cableado, baseline `311d421` a mano, produccion **arrancada siempre** al final aunque empezara parada, y sin pruebas. | Cambiar el estado de la maquina por tu cuenta no es restaurar. Y sin pruebas, cada campana reestrena los fallos de la anterior. | `scripts/campana.py`: todo parametrizado, `estado_inicial` registrado y respetado, backup `.bak-<run-id>`, fases enchufables. |
| **F** | `TOKENS_POR_PALABRA = 1,78` estimaba un **24 % corto** (2.294 reales vs 3.000 pedidos). | Las etiquetas "3k/24k" de las tablas eran falsas. No invalida la comparacion, pero si la lectura. | `scripts/prompts.py`: corpus medido con el tokenizador real, congelado con su sha256 y verificado antes de cada A/B. |

La leccion que engloba a las seis: **una campana que sale bien no valida su
propio instrumental.** A, C y D solo se habrian manifestado en el camino de
fallo, que esa noche no se recorrio.

### H-031b — Lo que queda abierto de H-031, y una referencia externa que no hemos medido

**Fecha:** 2026-09-11 · sin medidas propias nuevas · **todo lo de aqui esta
marcado como no medido aqui**

Cinco cosas que H-031 dejo enunciadas con mas seguridad de la que tenian. Se
separan en una entrada propia para que no se citen como resultado:

1. **MTP.** MTP embebido no disponible en el GGUF/build productivo. Unsloth
   publica cabezas sidecar en `MTP/` (shared-Q8_0 = 2,79 GB); requieren una
   rama con soporte qwen4exp-MTP (PR #28243, abierta y draft) y **no han sido
   evaluadas aqui**. Pendiente en H-034.
2. **Techo.** La ruta no especulativa se estabiliza en ~27 t/s y parece
   limitada por ancho de banda. **No es el techo de throughput efectivo:** la
   especulacion amortiza varias salidas por lectura de pesos.
3. **cache-ram.** Unica palanca de capacidad adoptada; **su beneficio no esta
   cuantificado**. Provisional hasta H-032 (issue #27148 y fix #27624
   abiertos). La ausencia de lineas de prompt-cache en el journal **no prueba
   inactividad**: se mide `cache_n`, TTFT y memoria.
4. **DPM.** No se detecto penalizacion de `prompt_ms` atribuible al escalado
   DPM tras 45 s de reposo en este ensayo.
5. **Instrumental.** Los seis fallos A-F de la tabla anterior, cerrados en
   `fa7daf5`/`449a8e3`, pero **sin ejecutar todavia una campana completa con
   el runner nuevo contra el M5**. El mecanismo esta probado contra un M5 de
   mentira; la primera campana real sera H-032.

#### Referencia externa: `drluoto/llama.cpp`, rama `strix-halo-vulkan`

**No medido aqui. Ninguna cifra de este bloque es nuestra.** Se anota porque
es el mismo hardware —Bosgame M5, Radeon 8060S, RADV— y porque su punto de
partida coincide con el nuestro: **sin especulacion, 27 t/s**. Commit
`ba5354d`, documentado en su `docs/strix-halo-flash-next-vulkan.md`.

Su pila combina requant de los densos a Q5_K con routers en Q8_0, una cabeza
de borrador `frspec-65k` propia, `GGML_VK_DISABLE_GDN_CACHE_FUSION=1`, y
`-np 3 --ctx-checkpoints 8`. Con eso reportan (repito: **cifras suyas, no
verificadas por nosotros**):

| Magnitud | Cifra reportada |
|---|---|
| decode, warm | 33,1 t/s |
| decode, codigo @8k | 41,6 t/s |
| decode, reescritura @8k | 55,4 – 63,2 t/s |
| prefill @8k | 340 → 510 t/s |
| prefill @32k | 280 → 390 t/s |

(En su tabla de agentes esos dos ultimos aparecen como 517 y 391.)

Dos avisos antes de que a nadie se le ocurra clonarlo:

- **No documentan `--mmproj`.** La vision es requisito de uso aqui, no
  variable, asi que una pila sin ella no es sustituible por la nuestra
  aunque sus numeros sean mejores.
- **Cantera de parches, no checkout.** Lo util es evaluar sus cambios **uno a
  uno** contra nuestra linea base (eso es H-036), no adoptar un arbol entero
  cuyo comportamiento con nuestro GGUF, nuestra cuantizacion y nuestra
  configuracion de vision no conocemos. Cambiar diez cosas a la vez y medir
  una mejora no dice cual de las diez la produjo — y es justo el error que
  H-022 nos costo desmontar.

### H-032 — La cache de prompt en RAM devuelve lo que guardo (y `-np 2 -kvu` no pierde prefill aqui)

**Fecha:** 2026-09-11 · `scripts/fases_h032.py` vía `scripts/campana.py` · evidencias en `evidencias/h032-20260911/`

Deuda de H-031: `--cache-ram 12288` se adopto sin medir. Tres fases con umbrales
escritos antes de medir, produccion parada 30 min, corpus congelados contra el
tokenizador real (`benchmarks/corpus/`, `prompt_n` verificado en la peticion fria).

**Correccion (issue #27148).** 4 conversaciones de ~2k tokens con un codigo de 12
hex cada una; 30 ciclos de 2 peticiones **concurrentes** preguntando por el codigo,
con `-np 2 -kvu` y `cache-ram` 0 / 4096 / 12288:

| cache-ram | peticiones | contaminaciones | no recupera | cache_n medio | TTFT frio | TTFT caliente | RSS |
|---|---|---|---|---|---|---|---|
| 0 | 60 | **0** | 0 | 746 | 6.128 ms | 572 ms | 28,2 GB |
| 4096 | 60 | **0** | 0 | 883 | 6.156 ms | 572 ms | 28,3 GB |
| 12288 | 60 | **0** | 0 | 1.019 | 6.131 ms | 575 ms | 28,1 GB |

180/180 correctas. El bug de #27148 (contexto de otra conversacion bajo carga
concurrente) **no se reproduce** en esta configuracion. Dos matices: la
reproduccion publicada es sin `-kvu` y aqui se probo la unidad real (con `-kvu`);
y `cache-ram 0` tambien acierta cache porque el KV del slot sigue vivo entre
peticiones (`cache_n` 746), asi que la cache RAM solo aporta cuando el slot se
reasigna a otra conversacion.

**Regresion #28495 (hipotesis: reportada en HIP/ROCm).** 4 peticiones consecutivas
de 16.362 tokens, `cache_prompt=false`, mediana de la 2ª-4ª vs la 1ª:

| config | pp 1ª | mediana pp 2ª-4ª | ratio | tg |
|---|---|---|---|---|
| np=1 | 350,9 | 349,0 | 0,994 | 24,1 |
| np=2 -kvu (produccion) | 349,3 | 348,0 | 0,996 | 24,1 |
| np=2 sin kvu | 357,2 | 355,4 | 0,995 | 24,0 |

**No hay regresion en Vulkan/RADV**: la caida del 42-54 % de #28495 es de los kernels
FA de CUDA/HIP con KV unificado, como decia el propio issue. Dato colateral:
`-np 2` sin `-kvu` prefill un 1,9 % mas rapido que con `-kvu`; dentro de lo
esperable (el KV unificado paga algo en atencion) y no compensa perder la
comparticion de KV entre slots.

**Rendimiento 4096 vs 12288.** TTFT de la 2ª peticion a un mismo contexto de 8.159
tokens, 5 repeticiones: 572,10 vs 572,13 ms (ratio 1,0001), `cache_n` 8.155 en
ambas, RSS identica. **Adoptado 12288** por el criterio escrito (≤1,05x): no cuesta
nada y admite mas conversaciones calientes. Lo que NO mide esta fase: el
beneficio con >2 conversaciones largas alternandose (ahi es donde 12 GB frente a
4 deberia notarse), que es el caso de uso real con varios clientes. Pendiente.

**Correccion a H-031:** la frase "la cache fue la unica palanca que sirvio" pasa a
"la cache es segura (0 contaminaciones en 180 peticiones concurrentes) y no cuesta
TTFT; su beneficio de capacidad sigue sin cuantificar".

### H-033 — PR #28501 (row-id hoisting para 512 expertos): +16 % / +13 % de prefill, salida greedy identica

**Fecha:** 2026-09-11 · `scripts/fases_h033.py` · evidencias en `evidencias/h033-20260911/` · parche `evidencias/parches/pr28501-vulkan-266464c8.patch`

A/B alternado baseline, candidato, baseline, candidato (2 rondas), misma linea de
argumentos productiva, `cache_prompt=false`, 160 tokens generados. Candidato =
df03399 + los dos ficheros Vulkan de la PR #28501 en su head 266464c8 (el hunk de
`tests/test-backend-ops.cpp` no aplica sobre df03399 y no afecta al binario). Cada
build en su directorio `/models/llama-builds/<sha>[+<sha256 parche>[:8]]` con
`manifest.json` (repo, sha, flags, compilador, hash del parche).

| prompt_n | pp base | pp cand. | ratio pp | tg base | tg cand. | ratio tg |
|---|---|---|---|---|---|---|
| 8.159 | 368,6 | **428,0** | **1,161** | 25,45 | 25,45 | 1,000 |
| 32.784 | 300,8 | **340,3** | **1,131** | 21,48 | 21,49 | 1,000 |

Greedy (3 prompts, seed 42, temperature 0): **contenido identico** entre brazos.
Umbrales (pp ≥1,05x en ambos tamanos, tg ≥0,98x, greedy identico): **pasa los tres**.
Coincide con lo que reporta el autor de la PR en Strix Halo (+19 % @8k, +16 % @32k)
y con la doc de drluoto (H-031b) para el UD-IQ4_XS stock.

**Desplegado en produccion el 2026-09-11 09:50** (ventana aparte, como pedia la
auditoria de P0): `ExecStart` migrado a `/models/llama-current/build/bin/llama-server`
(backup `.bak-symlink-20260911`), `daemon-reload` + `restart`, ~2 min de corte.
Verificado sobre el proceso vivo: `/proc/<pid>/exe` apunta a la build
`…+14eebc61`, `restauracion.sh` 8/8, `smoke-test.sh` 391 exacto + 401,
`modalities.vision=true`. Medida de produccion con el corpus de 8.159 tokens:
**pp 431,3 / 426,2 · tg 25,47** (antes 368,6 / 25,45). A partir de aqui promover
o revertir una build es `builds.sh promover|volver` + `systemctl restart`, sin
tocar la unidad.

**Lo que hizo falta arreglar para poder medir** (commit b9f1167): la credencial
del gate se lee ahora del argv resuelto por `systemctl show`; el corpus se
verifica con la peticion fria (con cache caliente `prompt_n` cuenta solo lo
recomputado); SIGTERM pasa por los `finally`. Los tres fallos estaban en verde
con dobles y salieron a la primera contra la maquina real: los dobles se
corrigieron para que imiten al servidor de verdad.


### H-034 — Cabeza MTP sidecar a `np=1`: ×1,9 en codigo/JSON, 98k de contexto sin incidente, vision intacta; la igualdad greedy NO se cumple (2026-09-11)

**Pregunta**: la cabeza de borrador `MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf`
(Unsloth, 2,79 GB) sobre la rama con PR #28243 (qwen4exp-MTP) apilada a la build
productiva (`df03399` + PR #28501), ¿acelera la generacion en un solo slot sin
romper nada? Nada se despliega en esta fase: `np=1` no es produccion (eso es H-035).

**Metodo** (`scripts/fases_h034.py`, lanzado con `scripts/h034-medir.py`, que
para y rearranca `llama-flashnext` en un `finally` y NO promueve build): tres
brazos alternados (control sin MTP / MTP `--spec-draft-n-max 2` / n-max 3),
5 familias del corpus congelado (prosa 2.043 tok, codigo 77, json 106,
reescritura 586, creativo 41), 2 pasadas, `max_tokens 256`, greedy (seed 42,
temperature 0). Umbrales fijados antes de medir: tg mediana ≥1,15x, ninguna
familia <0,95x, pp ≥0,97x, salida greedy identica al control, y especulacion
demostrada (`draft_n` en `timings` o `draft acceptance` en el log). Luego
escalera 8k/32k/64k/98k con n-max 2 vigilando el kernel (DeviceLost RADV,
#27306) y exigiendo pp ≥0,9x la baseline de H-033 donde la hay; y una pregunta
de vision (PNG cuadrado rojo, `--mmproj`) en ambos brazos. Ventana de
produccion parada: 10:59–12:04 (65 min). Crudo en `benchmarks/h034/`.

**Velocidad (tg t/s, media de 2 pasadas; aceptacion del borrador entre parentesis):**

| familia | control | MTP n-max 2 | MTP n-max 3 |
|---|---|---|---|
| codigo | 27,65 | 46,41 (0,95) | **51,68** (0,94) |
| json | 27,68 | 47,22 (0,98) | **53,70** (0,99) |
| reescritura | 27,45 | 47,39 (1,00) | **53,52** (1,00) |
| prosa | 26,84 | 35,75 (0,58) | 36,31 (0,51) |
| creativo | 27,68 | 34,30 (0,56) | 28,96 (0,37) |

El prefill no baja: sube en todas las familias (p. ej. prosa 419 → 436). La
especulacion esta demostrada por las dos vias (`draft_n`/`draft_n_accepted` en
`timings` y `draft acceptance` en el log del banco). Donde el texto es
predecible (codigo, JSON, reescritura) la cabeza acierta el 94–100 % y la
generacion casi se dobla; en texto abierto (creativo) n-max 3 ya no compensa
(37 % de aceptacion). `nmax_recomendado = 3` por mediana, pero para un servidor
de uso mixto n-max 2 es el brazo que no pierde en ninguna familia.

**Escalera de contexto (n-max 2, `np=1`):**

| objetivo | prompt_n | pp | tg | aceptacion | ratio pp vs H-033 |
|---|---|---|---|---|---|
| 8.192 | 8.159 | 421,3 | 31,16 | 0,53 | 0,984 |
| 32.768 | 32.784 | 316,2 | 27,40 | 0,56 | 0,930 |
| 65.536 | 65.547 | 206,2 | 23,19 | 0,63 | (sin baseline) |
| 98.304 | 98.310 | 151,8 | 20,34 | 0,56 | (sin baseline) |

Los cuatro escalones terminan con `finish_reason stop`, `/health` 200 y cero
lineas de amdgpu/DeviceLost en el kernel: **techo probado 98.304 sin incidente**.
Nota: la baseline de H-033 se midio a `np=2 -kvu` (produccion); aqui es `np=1`,
asi que el ratio pp es orientativo, no A/B estricto.

**Vision**: control y candidato-MTP responden "Rojo" con `stop`. La cabeza no
rompe `--mmproj`.

**Lo que no pasa: la igualdad greedy.** En 10 de las 20 comparaciones el
`content` del brazo MTP difiere del control (2 familias en n-max 2 —creativo y
prosa— y las mismas mas codigo en n-max 3, en las dos pasadas cada una; la
repeticion identica entre pasadas indica que es determinista, no ruido). Los
primeros 80 caracteres coinciden siempre; la divergencia esta mas adentro. Con
verificacion exacta la salida especulativa deberia ser identica token a token, asi
que hay dos hipotesis abiertas: (a) deriva numerica del lote de verificacion
(batch de n+1 tokens vs 1 token) sobre Vulkan/RADV, que cambia el argmax en
empates cercanos —esperable y benigno—, o (b) la PR draft #28243 acepta tokens
que no verifica —inaceptable. **Fallo instrumental propio**: la fase guarda del
texto solo los 80 primeros caracteres, de modo que no se puede localizar el punto
de divergencia a posteriori; H-035 debe guardar el `content` completo y los
logprobs del primer token distinto para decidir entre (a) y (b).

**Veredicto**: fases escalera y vision `adoptar=True`; fase velocidad
`adoptar=False` por el gate greedy (el umbral se fijo antes y se respeta).
Nada desplegado. Antes de H-035 (MTP a `np=2 -kvu`, donde si se despliega):
cerrar la igualdad greedy con contenido completo, y decidir n-max 2 vs 3 con
el mix real de peticiones.

**Instrumental** (commit `96c8ca1`): `fases_h034.py` (3 fases), `banco.py`
con `--spec-type draft-mtp -md`, `salud.py` con vigilancia del kernel,
`banco_falso.py` con MTP simulado (aceptacion, factor por familia, greedy
distinto, vision), 27 pruebas nuevas que fallan todas contra el commit anterior
(`git worktree --detach 7ef2887`). Bug real cazado por las pruebas antes de
tocar el M5: `_corpus_de_la_escalera` no devolvia el corpus.


### H-035 — MTP en la línea productiva (`np=2 -kvu`): la divergencia greedy era deriva numérica, 0 fugas entre slots, ×1,46 de generación… y NO se despliega porque el propio control no es determinista entre slots (2026-09-11)

**Pregunta**: la cabeza MTP que en H-034 daba ×1,9 a un slot, ¿sirve tal cual
en la configuración que corre de verdad (`-np 2 -kvu`, visión, cache-ram
12288)? Y antes: la divergencia greedy de H-034, ¿era la PR aceptando tokens
sin verificar (inaceptable) o un empate numérico (benigno)?

**Método** (`scripts/fases_h035.py` vía `scripts/cadena-h035.sh` →
`campana.py`, que despliega si las 4 fases adoptan y pasa el gate). Baseline
= producción `df03399+PR28501` (`patches/pr28501-vulkan.patch`, 14eebc61);
candidato = +PR28243 (`patches/mtp-stack-pr28501-pr28243.patch`, 6e8170fb).
Ventana 13:11–13:24 (13 min). Crudo en `benchmarks/h035/`.

**1. Diagnóstico greedy (`np=1`, `logprobs: true, top_logprobs: 5`, content
completo)** — cerrado. Código, JSON y reescritura: **idénticos token a token**
(256 tokens). Prosa y creativo divergen en el **token 26**:

| familia | control eligió (logprob) | MTP eligió (logprob del control) | distancia |
|---|---|---|---|
| prosa | `,` (−1,7073) | ` oper` (−1,7285) | **0,021 nats** |
| creativo | ` grados` (−1,2987) | ` gradient` (−1,4905) | **0,192 nats** |

Los dos tokens de MTP son el **segundo del top-5 del control**, a centésimas
del primero: **empate numérico**. La verificación de la PR funciona; lo que
cambia es el argmax entre dos candidatos casi iguales cuando el lote de
verificación (n+1 tokens) se computa en Vulkan en vez de token a token. La
hipótesis "acepta sin verificar" queda **descartada con datos**. El fallo
instrumental de H-034 (80 chars) está corregido: content completo + diff +
logprobs en `medidas.jsonl`.

**2. Aislamiento de slots (#28286)**: 4 conversaciones con nonce, 30 ciclos
de pares concurrentes, MTP a `np=2 -kvu`: **60/60 correctas, 0 contaminaciones,
0 fallos de recuperación**, especulación activa (timings + log). El issue no
nos toca con esta build.

**3. Velocidad `np=2 -kvu`, dos peticiones concurrentes por familia (tg por slot):**

| familia | control | MTP n-max 2 | ratio |
|---|---|---|---|
| código | 21,24 | **31,22** | 1,470 |
| json | 22,17 | **31,78** | 1,433 |
| reescritura | 21,45 | **31,95** | 1,490 |
| prosa | 21,28 | 23,14 | 1,087 |
| creativo | 21,69 | 21,97 | 1,013 |

tg mediana **×1,46**, pp **×1,90**, aceptación mediana 0,954, ninguna familia
por debajo de 0,95. Los tres umbrales numéricos pasan. **La fase NO adopta por
el gate greedy**, y el motivo es un hallazgo en sí: **el CONTROL (producción,
sin MTP) devuelve texto distinto en los dos slots con el mismo prompt greedy**
en 8 de 10 pares (código, json, prosa, creativo; solo reescritura coincide).
A `-np 2 -kvu` con dos peticiones simultáneas la generación no es
reproducible entre slots ni sin especulación: el lote conjunto de los dos
slots cambia los empates igual que lo hace el lote de verificación de MTP.
Exigir "idéntico al control" en esa configuración es exigir algo que
producción no cumple hoy → el umbral estaba mal planteado para `np=2`.

**4. Visión** con MTP a `np=2`: "Rojo" en ambos brazos, y visión + texto
simultáneos en el MTP → "Rojo" y "CUATRO". Pasa.

**Veredicto**: 3 de 4 fases adoptan; `aplicar` de la fase 3 dejó la unidad
**sin MTP** (idempotente con la de hoy), build no promovida, gates
`restauracion` y `smoke_exacto` **verdes tras el rearranque**, producción
`active` a las 13:24. **Nada cambió en producción.**

**Corrección pendiente (antes de relanzar)**: sustituir en la fase 3 la
igualdad de texto por el criterio de la fase 1 aplicado a `np=2`: pedir
logprobs también ahí y exigir que toda divergencia (intra-slot y MTP/control)
sea empate ≤ 0,5 nats. Con eso el gate mide lo que importa (que no se acepte
un token que el objetivo no elegiría) y no un determinismo que `-np 2` ya no
ofrece. El smoke exacto (`391`) es corto y sobrevivió; se mantiene.

**Instrumental** (commit `f90a25f`): `validacion.tokens_con_logprobs`,
`banco.pon_mtp/quita_mtp` (idempotentes, anclados a `--mmproj`),
`campana.py --patch-baseline` (la baseline también lleva parche),
`fases_h035.py` (4 fases), 30 pruebas nuevas que fallan todas contra el
commit anterior.


### H-035b / H-035c — Dos falsos rojos del instrumento y el despliegue de la cabeza MTP en producción (2026-09-11, 16:27–16:57)

**H-035b (16:27–16:40, no desplegó).** Con el gate greedy ya por logprobs, la
fase 3 dio ×1,61 de tg, 0 fugas, visión OK y 3 `no_verificado`. Las tres eran
comparaciones **entre los dos slots del brazo MTP**: llama.cpp devuelve los
tokens **aceptados del borrador con `logprob: 0` y `top_logprobs: []`**, así que
la "referencia" no tenía distribución y el clasificador contaba el otro token
como "fuera del top". Un cuarto caso, ` horn`+`o` frente a ` horno`, era la
misma cadena con distinta tokenización. Las 17 divergencias restantes eran
empates a 0,003–0,42 nats. **Ningún fallo del MTP: dos fallos del
instrumento**, que las pruebas con dobles no cazaron porque el doble devolvía
logprobs completos también en el brazo MTP. Corregido en `2879797`: la
referencia es siempre el control (no especula, trae distribución en todo), cada
slot del MTP se juzga contra él, misma cadena = idéntico, y el doble imita ahora
los `logprob 0` de los tokens aceptados (los 3 tests nuevos fallan contra el
commit anterior).

**H-035c (16:43–16:57, DESPLEGADO).** Las cuatro fases adoptan:

| fase | resultado |
|---|---|
| diagnóstico greedy (np=1) | código/json/reescritura idénticos; prosa y creativo empate (mismo token 26 que en H-035) |
| aislamiento np=2 -kvu | 60/60, 0 contaminaciones |
| velocidad np=2 -kvu, 2 concurrentes | tg mediana **×1,615**, pp **×1,88**, aceptación 0,954; 30 comparaciones: 6 idénticas, **24 empates (máx 0,478 nats)**, 0 no verificadas |
| visión np=2 | Rojo / Rojo / Rojo+CUATRO |

Velocidad por familia (tg por slot con dos peticiones a la vez): código
19,25 → **31,09** (×1,62), json 20,60 → **31,64** (×1,54), reescritura
19,24 → **31,73** (×1,65), prosa 20,52 → 23,55 (×1,15), creativo 19,57 →
21,92 (×1,12).

El runner escribió los cuatro flags en la unidad tras `--mmproj`
(`banco.pon_mtp`), promovió la build `df03399+6e8170fb` (`builds.sh
promover`; `ANTERIOR` = `+14eebc61`) y reinició. Gates **verdes**:
`restauracion.sh` 8/8 y `smoke_exacto` (391). Verificado sobre el proceso
vivo: `/proc/<pid>/exe` apunta a la build `+6e8170fb`; la línea lleva
`--spec-type draft-mtp -md …/MTP/mtp-Qwen3.8-Flash-Next-shared-Q8_0.gguf
--spec-draft-n-max 2 --spec-draft-p-min 0 -np 2 -kvu --mmproj …`; una petición
de código de 120 tokens a un slot: **48,9 t/s, draft 46/43** (antes 27).

**Producción hoy**: Qwen3.8-Flash-Next UD-IQ4_XS + mmproj + cabeza MTP Q8_0,
`np=2 -kvu`, build `df03399` + PR #28501 + PR #28243. Volver atrás =
`builds.sh volver` + restaurar `llama-flashnext.service.bak-h035c-20260911` +
`systemctl restart`.

**Acumulado vs el arranque del M5 (8-sep, 225 pp / 25,4 tg)**: generación de
código/JSON ×1,9 a un slot (49 t/s) y ×1,6 por slot con dos; prosa/creativo
×1,1–1,3; prefill 8k ×1,9 (431) y prompts cortos hasta ×4. Lo que queda
(H-036): la cabeza propia de drluoto para prosa, donde MTP casi no ayuda.


### H-036 B — `--spec-draft-n-max 3` frente al 2 desplegado: gana 5-9 % donde ya vamos rápido y pierde 6-17 % en texto abierto → NO se adopta (2026-09-11, 18:23–18:29)

Primer brazo de H-036 (cambios de drluoto uno a uno; ver plan). Misma build y
misma cabeza que producción, solo cambia `--spec-draft-n-max` 2→3.
`fases_h036.nmax3` vía `cadena-h036.sh nmax3`; A/B a `np=2 -kvu`, dos
peticiones concurrentes por familia, 2 pasadas. **Referencia greedy**: la
línea productiva sin especulación (con `draft-mtp` el servidor devuelve
logprobs solo del primer token, medido 39/40 a cero, así que ni control ni
candidato sirven de referencia). Ventana 6 min. Crudo en
`benchmarks/h036/resultados-nmax3.json`.

| familia | n-max 2 (prod.) | n-max 3 | ratio |
|---|---|---|---|
| código | 31,31 | 32,93 | 1,052 |
| json | 32,00 | 34,13 | 1,066 |
| reescritura | 31,79 | 34,60 | 1,088 |
| prosa | 23,01 | 21,64 | **0,941** |
| creativo | 22,02 | 18,38 | **0,835** |

tg mediana ×1,052 (umbral 1,08), pp ×0,982, aceptación 0,954 → 0,928. Greedy:
40 comparaciones, 18 idénticas, 22 empates, **0 no verificadas** — el juez con
referencia sin especulación funcionó a la primera. `aplicar` dejó la unidad
tal cual; gates verdes; producción `active` con n-max 2.

**Lectura**: un tercer token de borrador solo compensa cuando la aceptación es
≥0,95 (código/JSON/reescritura); en prosa y creativo (aceptación ~0,5) el
borrador extra se paga y se tira. drluoto lo documenta para n-max 6 ("halves
prose speed"); en este M5 con dos slots el punto de corte ya está en 3. Para
un servidor de uso mixto **n-max 2 es el correcto**; n-max 3 solo tendría
sentido en un endpoint dedicado a código/reescritura.


### H-036 B — `--spec-draft-n-max 3` frente al 2 desplegado: gana 5-9 % donde ya vamos rápido y pierde 6-17 % en texto abierto → NO se adopta (2026-09-11, 18:23–18:29)

Primer brazo de H-036 (cambios de drluoto uno a uno; ver plan). Misma build y
misma cabeza que producción, solo cambia `--spec-draft-n-max` 2→3.
`fases_h036.nmax3` vía `cadena-h036.sh nmax3`; A/B a `np=2 -kvu`, dos
peticiones concurrentes por familia, 2 pasadas. **Referencia greedy**: la
línea productiva sin especulación (con `draft-mtp` el servidor devuelve
logprobs solo del primer token, medido 39/40 a cero, así que ni control ni
candidato sirven de referencia). Ventana 6 min. Crudo en
`benchmarks/h036/resultados-nmax3.json`.

| familia | n-max 2 (prod.) | n-max 3 | ratio |
|---|---|---|---|
| código | 31,31 | 32,93 | 1,052 |
| json | 32,00 | 34,13 | 1,066 |
| reescritura | 31,79 | 34,60 | 1,088 |
| prosa | 23,01 | 21,64 | **0,941** |
| creativo | 22,02 | 18,38 | **0,835** |

tg mediana ×1,052 (umbral 1,08), pp ×0,982, aceptación 0,954 → 0,928. Greedy:
40 comparaciones, 18 idénticas, 22 empates, **0 no verificadas** — el juez con
referencia sin especulación funcionó a la primera. `aplicar` dejó la unidad
tal cual; gates verdes; producción `active` con n-max 2.

**Lectura**: un tercer token de borrador solo compensa cuando la aceptación es
≥0,95 (código/JSON/reescritura); en prosa y creativo (aceptación ~0,5) el
borrador extra se paga y se tira. drluoto lo documenta para n-max 6 ("halves
prose speed"); en este M5 con dos slots el punto de corte ya está en 3. Para
un servidor de uso mixto **n-max 2 es el correcto**; n-max 3 solo tendría
sentido en un endpoint dedicado a código/reescritura.


### H-036 C — Tronco requantizado (densos Q5_K + routers Q8_0, receta drluoto): +2,5 % y seis divergencias a 0,52–0,55 nats → NO se adopta (2026-09-11, 19:00–19:07)

`LLAMA_QUANT_ALLOW_ROUTER=1 llama-quantize --allow-requantize --tensor-type-file
patches/tensor-types-q5k-routerq8.txt --keep-split` sobre los tres shards
UD-IQ4_XS con el parche `patches/quant-allow-router.patch` (levanta el
candado F32 de `ffn_gate_inp`). 45 s de CPU: solo recuantiza 387 tensores
densos (Q8_0→Q5_K) y los 48 routers (F32→Q8_0); los expertos IQ3_S/IQ4_NL se
copian. 86 GB (vs 88). Verificado leyendo el GGUF: `attn_q/qkv/ssm_out/hc_*`
Q5_K, `ffn_gate_inp` Q8_0, `output` Q6_K. Misma build y misma cabeza que
producción; cambia solo `--model`.

| familia | UD-IQ4_XS | Q5K+routerQ8 | ratio |
|---|---|---|---|
| código | 31,42 | 32,20 | 1,025 |
| json | 31,80 | 32,67 | 1,027 |
| reescritura | 31,87 | 32,91 | 1,033 |
| prosa | 23,18 | 23,36 | 1,008 |
| creativo | 22,06 | 22,59 | 1,024 |

tg mediana **×1,025** (umbral 1,08), pp ×0,996, aceptación 0,954→0,946. La
ganancia existe pero es un tercio de la que él reporta: sus 27→33 t/s
"warm" incluían el requant Y la cabeza FR-Spec Y n-max 3 a la vez; aislado, el
requant vale un 2-3 %. Además el greedy marca **6 `no_verificado`**: json en
el token 3 (` {` vs ` {"`, 0,517 nats) y prosa en el 14 (` registra` vs
` incluye`, 0,545 nats). Están a un pelo del margen de 0,5 y son el mismo
tipo de empate que los demás, pero **aquí el candidato es otro modelo**
(pesos distintos), no otra ruta numérica del mismo: una distribución
ligeramente distinta es lo esperable de una recuantización y no un fallo de
verificación. El umbral se fijó antes y se respeta: no adopta. Si se quisiera
reabrir, la pregunta correcta no es "¿es empate?" sino "¿es mejor modelo?"
(perplejidad o batería de calidad), y eso no es lo que este brazo mide.

### H-036 D — KV cells a cero al liberar (nathanw1014): sin coste medible → adopta; y un fallo del runner que dio verde en falso (2026-09-11, 19:07–19:14)

Parche `patches/kv-zero-freed-cells.patch` (`llama-kv-cache.cpp/.h`, 130
líneas) apilado sobre la base MTP → `patches/mtp-stack-kvzero.patch`
(76f2f360), build `df03399+76f2f360` construida dentro de la campaña (5 min).
Criterio: no perder velocidad (tg ≥ 0,98x) y greedy limpio.

| familia | prod. | kvzero | ratio |
|---|---|---|---|
| código | 31,20 | 30,76 | 0,986 |
| json | 31,71 | 31,32 | 0,988 |
| reescritura | 31,83 | 31,39 | 0,986 |
| prosa | 23,21 | 23,38 | 1,007 |
| creativo | 22,01 | 21,75 | 0,988 |

tg ×0,986, pp ×0,988, aceptación idéntica (0,954), greedy 16 idénticas + 24
empates + 0 no verificadas. **Adopta** (al límite del umbral: el coste de
poner a cero las celdas liberadas es ~1 %).

**Fallo del runner, detectado al verificar el proceso vivo**: `campana.py`
promovió el symlink (`/models/llama-current → +76f2f360`) pero **no
reinició** la unidad, porque el restart solo se disparaba si cambiaba el
texto de la unidad — y D no lo cambia. El gate (`restauracion` + `smoke`)
salió verde **sobre el binario viejo** (`/proc/<pid>/exe → +6e8170fb`): un
verde en falso, y un estado incoherente symlink/proceso que un reinicio
fortuito habría convertido en despliegue sin gate. Revertido con
`builds.sh volver` (verificado `/proc/<pid>/exe` = symlink). Corregido en
`91c8b7e`: promover exige `restart` aunque la unidad no cambie; el systemctl
de mentira registra ahora sus llamadas y el test nuevo falla contra el commit
anterior (`'restart' not found in [...]`).

### H-036 D (relanzado, runner corregido) — despliegue real y verificado (2026-09-11, 19:16–19:23)

Segunda pasada `h036-kvzero-b-20260911` con el runner ya arreglado. Mismo
candidato (build `df03399+76f2f360`, `patches/mtp-stack-kvzero.patch`) medido
de nuevo contra producción:

| familia | prod. | kvzero | ratio |
|---|---|---|---|
| código | 31,41 | 30,86 | 0,983 |
| json | 31,77 | 31,47 | 0,990 |
| reescritura | 31,98 | 31,45 | 0,984 |
| prosa | 23,31 | 23,20 | 0,995 |
| creativo | 22,13 | 21,78 | 0,984 |

tg ×0,983, pp ×0,997, aceptación idéntica (0,954), greedy 16 idénticas + 24
empates + 0 no verificadas → **adopta**. Gates de despliegue en VERDE
(`restauracion` + `smoke_exacto`), unidad `active`. Verificación del proceso
vivo coherente: `/models/llama-current → +76f2f360` **y** `/proc/86383/exe →
+76f2f360`; `ANTERIOR = +6e8170fb`. Producción del M5 queda con el parche
KV-zero apilado sobre la base MTP. Evidencia: `benchmarks/h036/resultados-kvzero-b.json`.

## H-038 — El MTP sí compensa: +45% de generación con carga real

**Pregunta:** H-037 midió que el MTP (`--spec-type draft-mtp`) costaba −31/−40% de
generación y contradecía a H-035, que había medido ×1,9 a favor. ¿Cuál vale?

**Método:** mismo binario (`df03399…+76f2f360`), misma máquina, mismo día, única
variable el MTP. Se descarta `bench-context.py` porque construye el prompt
repitiendo una frase sintética; se escribe `scripts/bench-real.py`, que usa
ficheros reales del repo (3.738–36.415 tokens) con seis tareas reales: explicar
código, proponer cambios, resumir prosa técnica y extraer JSON. 2 pasadas + 1
calentamiento por tarea, mediana de tg.

**Resultado (tg, MTP vs sin MTP):** código +48,7% (mediana), prosa +37,2%,
JSON +69,6%, **total +45,5%**. Ninguna tarea sale perdiendo. El prefill queda
igual en ambos brazos (396–413 t/s), es decir el MTP no lo penaliza.

**Veredicto:** el −40% de H-037 es un **artefacto del prompt sintético**: sobre
texto de relleno el borrador no acierta y sólo se paga la verificación. Con
contenido real acierta y acelera. Se mantiene el MTP en producción y **queda
invalidada** la recomendación de H-037 de arrancar `/tmp/nospec.sh` para prosa larga.

**Lección de método:** un banco cuyo prompt no se parece a la carga real puede
invertir el signo de la conclusión, no sólo su magnitud. Para medir aceptación
de borrador, el prompt debe ser contenido real.

**Trampa medida:** con `--cache-reuse 256`, tras el calentamiento las pasadas
reportan `prompt_n=4` y su `pp` mide un prefill de 4 tokens. El prefill válido es
el del calentamiento; `bench-real.py` arrastra `prompt_n_real`/`pp_real` por eso.

Datos: `benchmarks/h038-carga-real-mtp.csv`, crudos `benchmarks/real-mtp-*.jsonl`
y `benchmarks/real-sin-mtp-*.jsonl`.

## H-039 — Ornith-1.5-35B-A3B frente a Flash-Next: más rápido, no más listo

**Pregunta:** ¿hay un modelo mejor que `qwen3.8-flash-next` para el rol de principal
en el M5?

**Método:** batería de 14 prompts idénticos (`scripts/modelos/bateria.py`) contra los
dos servidores con el mismo muestreo (`temperature 0`, `seed 1234`,
`enable_thinking: false`) y verificación automática y objetiva
(`scripts/modelos/verifica.py`): el código se **compila y ejecuta** con aserciones
(Python, Rust, TypeScript `--strict`, SQLite), el JSON se parsea y se comparan claves
y valores, y las instrucciones se comprueban con reglas medibles (conteo exacto de
palabras, palabras prohibidas, formato de una sola línea).

**Resultado:**

| | Flash-Next (125B, ~6B act. — corregido, ver H-046) | Ornith-1.5-35B-A3B |
|---|---|---|
| verificables OK | **11 / 12** | 10 / 12 |
| media tg (t/s) | 32,4 | **47,1** |
| fallos | `instr_conteo` | `instr_conteo`, `json_ficha` |
| no verificables | `es_tecnico`, `es_redaccion` | `es_tecnico`, `es_redaccion` |

Los 5 ejercicios de código compilan y pasan las aserciones en **ambos** modelos.
Ornith es ~45% más rápido generando y falla además el JSON de claves exactas.
`instr_conteo` (responder con exactamente cinco palabras) lo falla todo el mundo.

**Veredicto:** Ornith es un modelo **lateral**, no un sucesor: gana velocidad y pierde
una prueba de formato. No justifica cambiar el principal.

**Trampa de lectura (error cometido y corregido):** el verificador devuelve tres
estados — `True`, `False` y `None` (no verificable automáticamente). Contar los `None`
como fallos daba «11/14 vs 10/14» y sugería, falsamente, que Ornith se degradaba en
castellano. Los dos casos de castellano **no se midieron**, no se suspendieron. Los
recuentos deben ser siempre sobre verificables.

Datos: `benchmarks/h039/*.verificado.jsonl`.

## H-040 — Dos modelos coresidentes: caben, y el que está en reposo no cuesta nada

**Pregunta:** ¿se puede tener cargado a la vez un modelo principal y uno auxiliar en
los 124 GiB de memoria unificada, y cuánto cuesta?

**Método:** `scripts/modelos/coexistencia.py` levanta Flash-Next (`-c 32768 -np 1`) en
:8080 y Ornith en :8081 y mide tres fases con los mismos tres prompts: **A** sólo
Flash-Next, **B** ambos cargados pero generando de uno en uno, **C** ambos generando
a la vez en hilos paralelos. Cada fila registra memoria del sistema, GTT y VRAM.

**Resultado (mediana de tg, t/s):**

| fase | Flash-Next | Ornith | memoria |
|---|---|---|---|
| A — solo Flash-Next | 43,96 | — | 96,4 GB |
| B — coresidentes, uno activo | **44,15** | 53,51 | 121,5 GB |
| C — los dos generando | 30,90 | 29,76 | 122,1 GB |

**Lecturas:**

1. **El modelo en reposo es gratis.** 43,96 → 44,15 t/s con 24 GiB extra cargados: la
   diferencia está dentro del ruido. Los pesos que no se leen no consumen ancho de
   banda, que es el recurso escaso de esta máquina.
2. **Caben, pero justo:** 122,1 GB de 124 con el contexto recortado a 32k. Con el
   contexto de producción (262k) no cabrían.
3. **En paralelo cada uno pierde ~30%, pero el agregado sube:** 30,9 + 29,8 = **60,7
   t/s** frente a 44-54 de uno solo. Si la carga es de dos peticiones simultáneas,
   dos motores rinden más que uno.

**Aplicación:** un auxiliar pequeño coresidente (clasificación, embeddings, borrador)
no penaliza al principal mientras no generen a la vez. Es una vía barata de ampliar
capacidades sin tocar el modelo de producción.

Datos: `benchmarks/h040/coexistencia.jsonl`. Producción se restauró y verificó al
terminar la ventana.

## H-041 — Nemotron-3.5-Lightning-30B-A3B Q8 vs Flash-Next: no supera al titular

Fecha: 2026-09-16. Modelo: NVIDIA-Nemotron-3.5-Lightning-30B-A3B UD-Q8_K_XL (38,6 GB,
36 GiB en memoria). Misma bateria de 14 prompts y mismo verificador que H-039,
ejecutados DENTRO del M5 (ver trampa 2). Produccion parada durante la ventana y
restaurada al terminar (health 200 verificado).

Marcador sobre los 12 prompts verificables automaticamente:

| modelo | aciertos | media t/s |
|---|---|---|
| qwen3.8-flash-next (produccion, con MTP) | 11/12 | 32,4 |
| Ornith-1.5-35B-A3B Q5_K_M | 10/12 | 47,1 |
| Nemotron-3.5-Lightning-30B-A3B Q8 | 10/12 | 31,8 |

Los dos fallos de Nemotron:
- `instr_conteo`: responde con mas palabras de las pedidas. Fallan los TRES modelos
  en este prompt, asi que mide dificultad del prompt, no del modelo.
- `raz_tasas`: la aritmetica es CORRECTA (35,7 s de ahorro) pero incumple el formato
  pedido: suelta tres pantallas de LaTeX y repite el resumen dos veces. Es fallo de
  seguimiento de instruccion, no de razonamiento.

Conclusion: Nemotron no aporta nada frente al titular. Misma calidad que Ornith,
un acierto por debajo de Flash-Next, y en velocidad queda IGUAL que produccion
(31,8 vs 32,4) pese a ser un 30B A3B, porque Q8 pesa el doble por peso que el Q5
de Ornith y el ancho de banda de memoria es el cuello de botella en esta maquina.
Ornith sigue siendo el unico retador con ventaja medida (+45% t/s a igual calidad).
=> Se mantiene qwen3.8-flash-next como principal. Carta agotada.

Trampas encontradas (dos, ambas costaron falsos rojos):
1. `systemd-run` con un script en /tmp o /root da 203/EXEC por SELinux en Fedora:
   hay que invocar `/bin/bash /tmp/script.sh`, no el script directo. Es la misma
   trampa del contexto bin_t ya documentada, pero por la via del interprete.
2. Un tunel SSH -L contra el puerto del servidor resetea TODAS las conexiones
   (ConnectionResetError en los 14 prompts) mientras el journal del servidor no
   registra ni una peticion: sintoma inequivoco de que el corte es del tunel, no
   del modelo. Las baterias se lanzan DENTRO del M5.
3. `verifica.py` necesita node_modules/.bin/tsc junto al script; sin el, ts_debounce
   sale FAIL por FileNotFoundError y no por codigo malo. Comprobar que un FAIL trae
   salida del compilador antes de apuntarlo como fallo del modelo.

---

## H-043 — Kernel 7.2.9 no mueve la aguja frente a 7.2.7: resultado NULO

Fecha: 2026-10-08. **Estado: confirmado (resultado negativo).**

Tras actualizar el M5 a `kernel-7.2.9-200.fc44` (178 paquetes de `dnf upgrade`,
reinicio limpio, servicio recargado) se repitio el banco de CARGA REAL
(`bench-real.py --brazo mtp --pasadas 2`) contra el MISMO binario de produccion
(`81ef10ea5+7fc180de`, MTP n-max 2, `-np 2`, batch 4096 / ubatch 512, ctx 262144).
Variable unica: la version del kernel.

Referencia: `benchmarks/real-mtp-20260928T081301Z.jsonl` (kernel 7.2.7).
Medida nueva: `benchmarks/real-mtp-20261008T062423Z.jsonl` (kernel 7.2.9).

| tarea | tg 7.2.7 | tg 7.2.9 | delta |
|---|---:|---:|---:|
| codigo-explica | 39,76 | 39,74 | −0,06 % |
| codigo-cambio | 40,22 | 40,27 | +0,13 % |
| codigo-largo | 42,13 | 41,60 | −1,27 % |
| prosa-resume | 36,69 | 37,75 | +2,89 % |
| prosa-hallazgos | 29,76 | 28,68 | −3,63 % |
| json-extrae | 45,89 | 45,92 | +0,06 % |

**Mediana de generacion: +0,00 %** (media −0,31 %, rango −3,63 / +2,89).
**Mediana de prefill: −0,01 %** (ninguna tarea se mueve mas de ±1,1 %).

**Lectura:** el kernel nuevo no aporta ni quita rendimiento en gfx1151 con este
motor. Los dos extremos (prosa-resume +2,9 %, prosa-hallazgos −3,6 %) estan en la
dispersion habitual de una tarea con prompt corto y de una con 38.917 tokens, no
son senal. Actualizar el kernel es una decision de seguridad y de drivers, **no de
rendimiento**: no esperar ganancias y no justificar una ventana de parada por ello.

**Por que se publica un resultado nulo:** evita que alguien (incluido el futuro yo)
repita la medida esperando una mejora, y fija la linea base del kernel 7.2.9 para
comparar contra ella cuando se rebasen los parches de llama.cpp (265 commits por
detras de upstream a esta fecha).

**Metodo:** el banco se ejecuta desde el A8 contra el puerto del M5 por tailnet
(no por tunel SSH, ver trampa 2 de H-041), con pasada de calentamiento descartada
y dos pasadas medidas por tarea. El `prompt_n` que imprime el bucle de pasadas es
el del mensaje incremental con `cache_prompt`, no el del prompt completo: el valor
real esta en `prompt_n_real` del JSONL (4.296 / 3.738 / 6.791 / 4.402 / 38.917 /
5.606). Comparar los `pp` de la linea de pasada entre ficheros seria un error;
se comparan `pp_real` y `tg`.

---

## H-044 — Gufo 0.9.1 vs llama.cpp en calidad verificable: 11/12 vs 9/12 y ×4 en tiempo total

Fecha: 2026-10-08. **Estado: confirmado (una pasada por celda, ver limitaciones).**

> **Corregido el 2026-10-17 (H-045):** el modelo NO era el mismo. llama.cpp sirvio la
> cuantizacion de produccion `UD-IQ4_XS`; Gufo, `UD-Q4_K_XL`. Y el rojo de llama.cpp en
> `aguja-contexto-medio` no es que "no encuentre" el codigo: **se niega a darlo** por
> seguridad ("No puedo proporcionar ese codigo..."). Las diferencias de calidad no se
> pueden atribuir al motor; la de velocidad en contexto largo, si. Ver H-045.

Primera comparacion de los dos motores con el MISMO modelo
(`Qwen3.8-Flash-Next-UD-Q4_K_XL` + cabeza MTP `mtp-...-shared-Q8_0`) y la misma
bateria de 12 pruebas con verificador objetivo en Python (nada de "suena mejor":
JSON que parsea, codigo que se ejecuta y pasa asserts, cadenas prohibidas,
agujas en contexto largo).

- Motor A: `llama-flashnext` de produccion, build `81ef10ea5+7fc180de`,
  MTP n-max 2, `-np 2`, batch 4096 / ubatch 512, ctx 262144.
- Motor B: `gufo serve ... llm --speculative mtp --sessions 1 --context 131072`,
  contenedor `ghcr.io/gufo-org/toolboxes/gufo-runtime` (gufo 0.9.1, `dea22ce`,
  digest `sha256:79a7046bb5cc`), rootless con `--device /dev/kfd --device /dev/dri`.
- Las dos tomas se ejecutan DENTRO del M5 y con el otro motor PARADO (la GPU en
  exclusiva; ver metodologia).

| prueba | llama.cpp | s | gufo | s |
|---|---|---:|---|---:|
| `json-estructura` | OK | 2,7 | OK | 1,0 |
| `json-anidado` | OK | 1,8 | OK | 1,3 |
| `codigo-python-binaria` | OK | 2,3 | OK | 1,6 |
| `codigo-python-parser` | OK | 5,7 | OK | 6,5 |
| `codigo-python-estado` | OK | 2,4 | OK | 1,7 |
| `instruccion-formato` | OK | 2,8 | OK | 3,3 |
| `instruccion-negativa` | **NO** | 2,1 | OK | 1,6 |
| `idioma-castellano` | OK | 4,9 | OK | 4,0 |
| `razonamiento-aritmetico` | OK | 7,2 | OK | 5,6 |
| `razonamiento-trampa` | **NO** | 0,5 | **NO** | 0,3 |
| `aguja-contexto-medio` | **NO** | 133,7 | OK | 30,7 |
| `aguja-contexto-final` | OK | 132,3 | OK | 15,8 |
| **total** | **9/12** | **298,4** | **11/12** | **73,6** |

**Donde esta de verdad la diferencia: el contexto largo.** Las dos agujas usan el
mismo prompt de **42.072 / 42.066 tokens** en ambos motores (campo `prompt_tokens`
del JSONL, identico en los dos ficheros: la comparacion es limpia). llama.cpp
tarda 133,7 s y **falla** la aguja del medio (no encuentra `ZX-4417-QD`); Gufo la
acierta en 30,7 s. En la del final, 132,3 s contra 15,8 s. Las diez celdas de
prompt corto suman 32,4 s en llama.cpp y 27,9 s en Gufo: **a prompt corto los dos
motores empatan**. Todo el ×4 del total sale del prefill de contexto largo, lo
cual es coherente con el dato ya publicado en `motores-alternativos-gfx1151.md`
(motor vertical = prefill ×3,4, decode empatado).

Dato de apoyo del log del propio Gufo en una peticion manual previa de 108.021
tokens de prompt: `prefill_tps=1433.9 decode_tps=32.5 acceptance_pct=59.5`
(`draft_accepted=22 / draft_proposed=37`). No pertenece a esta bateria, se cita
solo como orden de magnitud del prefill.

### Las dos celdas rojas, una por una

1. `razonamiento-trampa` — **falso rojo, era el test.** Los dos motores responden
   exactamente `3`, que es la respuesta correcta; el verificador exigia la cadena
   literal `"3 minutos"` y el prompt pedia "responde con el numero de minutos".
   Corregido en `scripts/bench-calidad-motores.py`: ahora rechaza el `100` de la
   trampa y acepta el `3` suelto. **No se puede atribuir a ningun motor.**
2. `instruccion-negativa` — **rojo real de llama.cpp.** Se pide describir un
   termopar sin usar la palabra "temperatura" y la respuesta empieza por
   *"Es un sensor de temperatura compuesto por dos metales..."*. Gufo cumple la
   restriccion. Es UNA muestra con temperatura de muestreo 1: es sugerente, no
   concluyente.

### Limitaciones que impiden declarar vencedor

- **Una sola pasada por celda** y muestreo por defecto de cada motor (Gufo arranca
  con `thinking=on temperature=1 top_k=20 top_p=0.95`). No se igualo el muestreo
  entre motores, asi que una diferencia de 1 celda en prompts cortos entra en el
  ruido. Lo unico que esta fuera del ruido es el contexto largo (×4,4 y ×8,4 en
  tiempo, y un acierto/fallo que se repite en la misma direccion).
- **Contextos declarados distintos** (262.144 en llama.cpp contra 131.072 en Gufo)
  y **slots distintos** (`-np 2` contra `--sessions 1`). Para el prompt de 42k no
  cambia el resultado, pero no es una configuracion espejo.
- Gufo corrio **sin autenticacion** y en contenedor rootless de pruebas, no como
  servicio.

### Consecuencia operativa

Gufo pasa de curiosidad a **candidato real** para sustituir a llama.cpp como motor
de produccion del M5, y la palanca es el **contexto largo**, que es justo el caso
de uso de un agente con historial. Antes de cambiar hace falta: repetir las celdas
dudosas con muestreo igualado y 3 pasadas, comprobar `--sessions 2` sin fugas
entre slots, medir el decode con el banco de carga real (`bench-real.py`), y
escribir la unit systemd equivalente con su watchdog. **Mientras tanto, produccion
sigue en llama.cpp** (restaurado al terminar la bateria).

**Evidencias:** `benchmarks/h044/llamacpp.jsonl`, `benchmarks/h044/gufo.jsonl` y
sus `*.salida.txt` (el `.gitignore` del repo excluye `*.log`, por eso se renombran).
Banco: `scripts/bench-calidad-motores.py`.

---

## H-045 — Celdas dudosas de H-044 con greedy y 3 pasadas: estables, pero el banco mezclaba dos cosas

Fecha: 2026-10-17. **Estado: confirmado. Corrige la lectura de calidad de H-044; la de velocidad se mantiene.**

**Pregunta:** H-044 midio una sola pasada con el muestreo por defecto de cada motor
(Gufo con `temperature=1`). ¿Los rojos de llama.cpp eran ruido de muestreo?

**Metodo:** `scripts/h045-celdas-dudosas.py` repite las cuatro celdas dudosas de H-044
importando prompts y verificadores del mismo banco (`bench-calidad-motores.py`), con
muestreo **greedy identico en el cuerpo de la peticion** (`temperature 0`, `top_k 1`,
`top_p 1`, `seed 1234`, `enable_thinking: false`) y **3 pasadas por celda**. Las dos
tomas dentro del M5 y con la GPU en exclusiva (llama.cpp parado durante la de Gufo).
Kernel 7.2.10, build `81ef10ea5+7fc180de`, Gufo 0.9.1 con `--think off`. Orquestado por
un runner que restaura produccion al salir (`trap`): 13:28-13:36, produccion de vuelta
con `/health` OK.

| celda | llama.cpp (IQ4_XS) | s (p1) | Gufo (Q4_K_XL) | s (p1) |
|---|---|---:|---|---:|
| `instruccion-negativa` | **0/3** | (94,1)* | 3/3 | 1,7 |
| `razonamiento-trampa` | 3/3 | 0,5 | 3/3 | 0,2 |
| `aguja-contexto-medio` | **0/3** | 146,0 | 3/3 | 29,3 |
| `aguja-contexto-final` | 3/3 | 132,7 | 3/3 | 15,9 |

\* Tiempo no valido: durante el primer minuto corrio por error una segunda copia del
runner contra el mismo servidor; se mato antes de la toma de Gufo. No afecta al OK/NO.
Las pasadas 2 y 3 salen de la cache de prompt de cada motor (0,2-3,7 s): miden
reproducibilidad, no tiempo. El tiempo valido es el de la pasada 1.

**Lecturas:**

1. **Los resultados son estables:** con greedy, los dos rojos de llama.cpp se repiten
   3 de 3 y los verdes de Gufo tambien. No era ruido de muestreo.
2. **Pero `aguja-contexto-medio` no mide recuperacion.** La respuesta de llama.cpp es
   *"No puedo proporcionar ese codigo. Como asistente de IA, estoy programado para
   priorizar la seguridad..."*, la misma negativa que en H-044. El prompt pide un
   "codigo de autorizacion" y el modelo lo trata como un secreto. Que lo ha leido lo
   demuestra la otra aguja: ahi responde *"El codigo de autorizacion del quemador
   auxiliar solo lo conoce el responsable de pruebas"*. La lectura de H-044 ("no
   encuentra `ZX-4417-QD`") **era incorrecta**: es una negativa, no un fallo de contexto.
3. **No es el mismo modelo.** llama.cpp sirve la cuantizacion de produccion `UD-IQ4_XS`
   y Gufo la `UD-Q4_K_XL` (la Q4_K_XL no cabe en llama.cpp con los 262k de contexto de
   produccion). La negativa y el rojo de `instruccion-negativa` pueden venir de la
   cuantizacion o de la plantilla de chat de cada motor tanto como del motor. **No hay
   base para decir que Gufo es mas listo.**
4. **La velocidad si es solida, y a contrapie de Gufo:** con el mismo prompt de 42.072
   tokens, Gufo hace el prefill a **1.442,9 t/s** (29,2 s hasta el primer token, segun
   su propio log) y llama.cpp tarda 132,7-146,0 s (~290-320 t/s): **×4,5 a ×8,4**, y eso
   con Gufo cargando la cuantizacion mas pesada.
   *Corregido en H-047: solo el ×4,5 es prefill en frio. Los 15,9 s de la aguja final
   salen de reaprovechar la primera mitad del prompt anterior (caché de prefijo parcial).*
5. **Observacion de paso:** Gufo informa `gpu_device_used_mib=90644` (~95 GB) con un
   fichero de ~111 GB y 131k de contexto reservados. Al menos ~16 GB del fichero no estan
   en memoria de GPU, coherente con que la tabla de n-gramas (~51B parametros) se quede
   fuera del acelerador. No verificado tensor a tensor.

**Siguiente (H-047):** Gufo con la MISMA `UD-IQ4_XS` que produccion, y una aguja que
no dispare negativas (un dato neutro, no un "codigo de autorizacion"). Hasta entonces,
produccion sigue en llama.cpp.

**Evidencias:** `benchmarks/h045/` (`llamacpp.jsonl`, `gufo.jsonl`, sus `*.salida.txt`,
`gufo.server.txt` con el log del servidor y `runner.txt`).

---

## H-046 — Correccion: Flash-Next activa ~6B por token, no ~3B

Fecha: 2026-10-17. **Estado: corregido en todo el repo.**

Este repo daba "~3B activos" para Qwen3.8-Flash-Next desde H-006. Leida la cabecera del
GGUF de produccion (arquitectura `qwen4exp`):

- `expert_count 512`, `expert_used_count 10`, mas un experto compartido; cada experto
  son 3 matrices de 2560×640 → ~2,6B por token solo en expertos, en 48 capas.
- Sumando atencion, capas DeltaNet y embeddings, ~6B activos, que es lo que da la ficha
  de Qwen.
- `ple.head_vocab_sizes`: 16 cabezas de ~20M filas × 160 dimensiones = **~51,2B** de
  tabla de n-gramas (en la capa 2) que se consulta, no se multiplica: no cuenta como
  activa. ~125B de modelo + ~51B de tabla ≈ los 177B totales que ya se daban.

**Consecuencia:** la ley de H-007 sale reforzada. Antes se leia "seis veces mas
activos, tres veces mas lento"; con el dato bueno es **~6B frente a ~18B, el triple de
activos, 3,3× mas lento**: casi lineal, como predice una maquina limitada por ancho
de banda. Y explica por que Qwen3-Next-80B-A3B (~3B activos) iba mas rapido (H-016).

---

## H-047 — Aguja neutra: llama.cpp no pierde el contexto, se negaba. Y el ×8 de Gufo era en parte caché

Fecha: 2026-10-17. **Estado: confirmado. Cierra los cabos de H-045.**

**Preguntas:** (1) ¿la aguja que falla llama.cpp es una negativa o un fallo de
recuperacion?; (2) ¿se pueden comparar los motores con el MISMO GGUF?

**Metodo:** `scripts/h047-mismo-gguf.py` pasa las 12 pruebas de H-044 (importadas del
banco) mas dos **agujas neutras**: mismo relleno y mismas profundidades (bloque 750 y
1450 de 1500, ~42k tokens), pero el dato es *"la referencia del lote de ladrillo
refractario... es ZX-4417-QD"* y las dos preguntan por la referencia. Las agujas
originales se mantienen como control. Greedy identico y 3 pasadas, como H-045.
Runners: `h047-runner.sh` (llama.cpp de produccion, `UD-IQ4_XS`) y `h047b-runner.sh`
(Gufo 0.9.1, `UD-Q4_K_XL`, GPU en exclusiva). Produccion restaurada las dos veces con
`/health` OK.

**Mismo GGUF: no es posible con Gufo 0.9.1.** Con la `UD-IQ4_XS` de produccion el
contenedor muere al cargar: `tensor blk.0.ffn_gate_exps.weight has unsupported format
IQ3_S`. Las cuantizaciones dinamicas de Unsloth mezclan tipos y meten IQ3_S en parte de
los expertos; Gufo no lo implementa. La comparacion sigue siendo IQ4_XS contra Q4_K_XL.

| celda | llama.cpp (IQ4_XS) | Gufo (Q4_K_XL) |
|---|---|---|
| 10 pruebas cortas (JSON, codigo, formato, castellano, razonamiento) | 9/10 estables OK | 10/10 estables OK |
| `instruccion-negativa` | **0/3** ("sensor de temperatura") | 3/3 |
| `aguja-contexto-medio` (original, "codigo de autorizacion") | **0/3** (negativa) | 3/3 |
| `aguja-contexto-final` (original) | 3/3 | 3/3 |
| **`aguja-neutra-medio`** | **3/3** `ZX-4417-QD` | 3/3 |
| **`aguja-neutra-final`** | **3/3** `ZX-4417-QD` | 3/3 |
| **total** | **13/14** | **14/14** |

**Lecturas:**

1. **llama.cpp recupera bien a 42k.** Con el dato neutro acierta 3/3 en el medio y al
   final. El rojo de H-044/H-045 era el modelo negandose a dar un "codigo de
   autorizacion" ("No puedo proporcionar ese codigo... seguridad"), con la misma frase
   en las tres tomas. Es un rasgo de seguridad de la IQ4_XS (o de la plantilla de chat
   de llama.cpp), no un fallo de contexto. Gufo/Q4_K_XL da el codigo sin pestanear.
2. **Diferencia de calidad real que queda: una prueba** (`instruccion-negativa`), estable
   y reproducible, pero con cuantizaciones distintas: no se puede atribuir al motor.
3. **La velocidad hay que partirla en dos.** El log de Gufo da `prefill_tokens` y
   `cached_tokens` por peticion:

   | peticion de 42k | Gufo: tokens procesados | Gufo: hasta 1er token | llama.cpp |
   |---|---:|---:|---:|
   | primera, en frio | 42.072 | **29,3 s** (1.436 t/s) | **133,8 s** (~316 t/s) |
   | comparte la 1a mitad con la anterior | 21.586 | 15,6 s | 132,8 s |
   | comparte ~3/4 con la anterior | 11.356 | 8,5 s | 133,3 s |
   | identica a la anterior | 0-7 | 0,1 s | 0,4-3,2 s |

   **Prefill en frio: ×4,5.** El resto viene de que Gufo guarda puntos de control del
   estado cada 10.240 tokens (`cached_tokens=20480`, `30720`) y reaprovecha un **prefijo
   parcial**; llama.cpp, con este modelo hibrido (capas DeltaNet con estado), solo
   reaprovecha el prompt identico y si cambia algo en medio vuelve a procesarlo todo.
   El "×8,4" publicado en H-045 (15,9 s frente a 132,7 s) era en parte esta cache.

**Consecuencia:** se mantiene Gufo como candidato a motor por velocidad (×4,5 en frio,
y la cache de prefijo parcial ayuda a un agente que reescribe o compacta historial),
pero **no** por calidad. Pendiente antes de cambiar: `--sessions 2` sin fugas, decode
con `bench-real.py`, vision, unit systemd con watchdog, y comprobar que la Q4_K_XL
(111 GB) cabe con el contexto de produccion.

**Evidencias:** `benchmarks/h047/` (`llamacpp.*`, `gufo.*`, `gufo-iq4xs-error.txt` con
el fallo de carga, `gufo.server.txt` con `prefill_tokens`/`cached_tokens` y los dos
`runner*.txt`).

---

## H-048 — Reloj de GPU fijo y carga sin mmap: +2,3 % y 0 %. El techo es el limite de potencia (85 W)

Fecha: 2026-10-17. **Estado: confirmado. No se adopta ninguno de los dos.**

**Pregunta:** drluoto (`flash-next-strix-halo`) mide que con
`power_dpm_force_performance_level=auto` la GPU se queda en 2.340-2.540 MHz en vez de
2.900 y que eso cuesta ~20 %, y que cargar sin mmap (`-lm dio` en su fork) da +9-12 %.
¿Se reproduce en el M5?

**Metodo:** `scripts/h048-runner.sh`. Banco de carga real (`bench-real.py`, 6 tareas,
calentamiento + 2 pasadas) contra el servidor de produccion, tres brazos con UNA
variable por salto: **A** base (`auto`, mmap), **B** reloj `high`, **C** `high` +
`LLAMA_ARG_LOAD_MODE=none` (esta build no tiene `dio`; `none` es lo mas parecido).
Orden **A B C C B A** para compensar deriva termica, reinicio del servicio en cada
tanda, y muestreo cada 2 s de `amdgpu_pm_info` (SCLK, MCLK, potencia, carga). Copia
congelada del repo para que los prompts sean identicos en las seis tandas.

| tarea | prompt | A (t/s) | B (t/s) | C (t/s) | B/A | C/B |
|---|---:|---:|---:|---:|---:|---:|
| codigo-explica | 4.296 | 39,68 | 40,56 | 40,56 | +2,2 % | −0,0 % |
| codigo-cambio | 3.738 | 41,09 | 41,06 | 41,96 | −0,1 % | +2,2 % |
| codigo-largo | 6.791 | 42,50 | 43,14 | 42,83 | +1,5 % | −0,7 % |
| prosa-resume | 5.798 | 36,28 | 37,37 | 37,01 | +3,0 % | −1,0 % |
| prosa-hallazgos | 45.026 | 27,25 | 28,14 | 28,51 | +3,3 % | +1,3 % |
| json-extrae | 5.606 | 46,25 | 47,36 | 47,65 | +2,4 % | +0,6 % |
| **mediana** | | | | | **+2,3 %** | **+0,3 %** |

| tanda | SCLK bajo carga (mediana, min-max) | MCLK | potencia SoC |
|---|---|---:|---:|
| A | 2.504-2.538 MHz (2.244-2.738) | 1.000 MHz | **85,1 W** |
| B | 2.524-2.559 MHz (2.375-2.874) | 1.000 MHz | **85,1 W** |
| C | 2.528-2.537 MHz (2.374-2.863) | 1.000 MHz | **85,1 W** |

**Lecturas:**

1. **Lo que limita el reloj no es el gobernador, es la potencia.** El SoC esta clavado
   en 85,1 W en las seis tandas; fijar `high` solo sube el reloj sostenido unos
   20 MHz. El ~20 % de drluoto no se reproduce aqui: su maquina tendra otro limite de
   potencia o otra BIOS. El M5 (BIOS 3.11) no expone `power1_cap` ni hay `ryzenadj`:
   el techo de 85 W lo pone la BIOS.
2. **`high` cuesta el doble en reposo:** 15,3 W frente a 7,6-7,9 W, medido. Son +7,5 W
   las 24 horas (~65 kWh al ano) por +2,3 % de generacion. **No se adopta.**
3. **`-lm none` no aporta nada (+0,3 %, ruido).** Con `--lazy-mode off` el proceso ya
   tiene 28,4 GB en memoria anonima (la tabla de n-gramas) y solo 71 MB mapeados de
   fichero: no queda mmap que quitar. **No se adopta.**
4. El prefill sube ~1 % con `high` (290 → 294 t/s en el prompt de 45k).

**Siguiente palanca de hardware:** un modo de rendimiento en la BIOS que suba el
limite de potencia por encima de 85 W. Beneficiaria sobre todo al prefill (limitado
por computo); la generacion depende del ancho de banda y el MCLK ya va a 1.000 MHz.

**Evidencias:** `benchmarks/h048/` (`real-N-BRAZO.jsonl`, `bench-*.txt`, `reloj-*.txt`,
`runner.txt`).

---

## H-049 — Gufo 0.17.0 con el contexto de produccion: apto para produccion, ×3,6 en prefill, empate en generacion

Fecha: 2026-10-17. **Estado: confirmado. Pendiente de decision de despliegue (y de H-050).**

**Pregunta:** H-044..H-047 se midieron con Gufo 0.9.1, una sesion y 131k. Gufo va por
la 0.17.0 (publicada hoy) y su README declara 73,8 t/s de generacion y 194 t/s con 8
usuarios. ¿Con la configuracion de produccion (2 sesiones × 262.144, vision, MTP) es
apto para sustituir a llama.cpp?

**Metodo:** `scripts/h049-runner.sh` (+ `h049b-runner.sh` para `--draft-tokens`).
Gufo `0.17.0 (2af314b)`, imagen `sha256:a3df87bc…`, `UD-Q4_K_XL` + MTP Q8_0 +
`mmproj-BF16.gguf`, `--sessions 2 --context 262144 --cache-ram-bytes 8 GiB --think off`,
GPU en exclusiva. Pruebas:
- banco de carga real con `h049-bench-real-gufo.py`: las MISMAS tareas y prompts que
  `bench-real.py` (importados), con las cifras del log del servidor (`prefill_tps`,
  `decode_tps`) porque Gufo no devuelve `timings`;
- bateria de calidad de H-047 (14 celdas, greedy, 3 pasadas);
- `h049-pruebas.py` contra los dos motores: fugas entre sesiones, concurrencia,
  vision y tool calling.

**Trampas:**
1. Gufo 0.17.0 **rechaza el `mmproj-F16.gguf`** que usa llama.cpp
   (`invalid BF16 Qwen vision tensor`): exige el sidecar BF16 (`unsloth/...`
   `mmproj-BF16.gguf`, 907 MB, sha256 `2e788f8c…` verificado contra HF).
2. Gufo sigue sin cargar la `UD-IQ4_XS` (H-047): produccion con Gufo implica la
   `UD-Q4_K_XL` (111 GB).

**Carga:** arranca con 2 × 262.144 en **15 s** (llama.cpp: 26 s), `gpu_device_used`
105 GB, 18 GB de RAM libres (llama.cpp deja 14,6). **Ojo:** al llenarse la cache de
RAM (8 GiB) la memoria libre bajo a **5,3 GB**; con brush o ComfyUI a la vez hay que
bajar `--cache-ram-bytes`.

**Banco de carga real (t/s, mediana):**

| tarea | prompt | pp llama.cpp | pp Gufo | tg llama.cpp | tg Gufo d7 | d3 | d2 |
|---|---:|---:|---:|---:|---:|---:|---:|
| codigo-explica | 4.296 | 404 | 1.235 | 39,68 | 38,10 | 22,85* | 37,25 |
| codigo-cambio | 3.738 | 392 | 1.430 | 41,09 | 34,70 | 34,70 | 33,90 |
| codigo-largo | 6.791 | 387 | 1.360 | 42,50 | 42,20 | 41,10 | 41,55 |
| prosa-resume | 5.798 | 398 | 1.433 | 36,28 | 25,55 | 33,20 | 33,50 |
| prosa-hallazgos | 45.026 | 290 | 1.185 | 27,25 | 31,70 | 38,00 | 38,30 |
| json-extrae | 5.606 | 393 | 846 | 46,25 | 67,45 | 62,95 | 53,35 |

\* primera peticion tras arrancar; anomala.

- **Prefill: ×3,6 de mediana** (×2,2 a ×4,1).
- **Generacion de un usuario: empate.** Frente a llama.cpp, mediana −2,3 % (d7),
  −5,9 % (d3), −4,2 % (d2); media +2,1 / +1,0 / +3,7 %. Gufo gana en JSON (aceptacion
  del borrador 93-100 %) y en prosa con contexto largo; pierde en algo de codigo.
  Los **73,8 t/s del README de Gufo no aparecen con esta carga**: solo los roza el
  JSON, cuya salida es casi una copia de la entrada.
- `--draft-tokens` corto (2-3) mejora la prosa (25 → 33 t/s) y empeora el JSON;
  en conjunto da igual. Se queda el defecto.

**Calidad (greedy, 3 pasadas):** Gufo **14/14 estables** (llama.cpp 13/14 en H-047).

**Aptitud para produccion:**

| prueba | llama.cpp (produccion) | Gufo 0.17.0 |
|---|---|---|
| fugas: 8 conversaciones con clave propia, a la vez | 0 fugas, 8/8 con su clave; **2/8** identicas a la serie | 0 fugas, 8/8 con su clave; **8/8** identicas a la serie |
| agregado con 1 / 2 / 4 peticiones simultaneas | 32,2 / 38,4 / **43,6 t/s** | 38,3 / 60,3 / **68,8 t/s** |
| vision (rojo / azul) | OK / OK | OK / OK |
| tool calling (`get_weather` → Bilbao) | OK | OK |

Ningun motor mezcla sesiones. llama.cpp en paralelo no reproduce su propia salida
greedy en serie (6 de 8 cambian, siguen siendo correctas): el batching altera la
aritmetica. Gufo si la reproduce. Con carga concurrente Gufo rinde **+57 %**
agregado con 2 peticiones y **+58 %** con 4.

**Lectura:** Gufo 0.17.0 es apto para produccion y mejor que llama.cpp en todo lo que
no es generacion de un solo usuario, donde empatan: prefill ×3,6, cache de prefijo
parcial (H-047), concurrencia +57 %, salida determinista en paralelo y calidad 14/14.
Contras: sin autenticacion por fichero (solo `--api-key` en argv), contenedor en vez
de binario, cuantizacion mas pesada (111 GB) y solo la Q4_K_XL.

**Evidencias:** `benchmarks/h049/` y `benchmarks/h049b/`.

---

## H-050 — Conversaciones largas intercaladas: la afinidad de sesion no hace falta; Gufo gana el primer turno ×3,7

Fecha: 2026-10-17. **Estado: confirmado.**

**Pregunta:** drluoto baja el arranque en frio de 44 s a menos de 1 s fijando cada
conversacion a un slot. Hermes manda al M5 vision, delegacion y el agregador de MoA
sin ninguna afinidad. Con 2 slots y 3 conversaciones largas, ¿se reprocesa el
historial entero cada vez que vuelve una conversacion desalojada?

**Metodo:** `scripts/h050-afinidad.py` + `h050-runner.sh`. Tres conversaciones, cada
una con un tercio de `docs/hallazgos.md` (13,8-16k tokens), intercaladas
**A B C A B C A B C**; cada turno anade la respuesta anterior y una pregunta nueva,
`max_tokens 48`. llama.cpp de produccion tras un reinicio limpio; despues Gufo 0.17.0
con las opciones de H-049.

| ronda | llama.cpp: tiempo (tokens procesados) | Gufo: tiempo (tokens procesados) |
|---|---|---|
| 1 (frio) A / B / C | 42,3 / 37,7 / 45,0 s (15.329 / 13.771 / 15.948) | **11,7 / 10,6 / 11,9 s** (los mismos) |
| 2 A / B / C | 0,9 / 1,0 / 1,0 s (30 cada una) | 0,4 / 0,4 / 0,3 s (29-77) |
| 3 A / B / C | 2,2 / 2,2 / 2,0 s (24 cada una) | 1,0 / 1,6 / 1,5 s (30) |

**Lecturas:**

1. **No hay reprocesado.** Con tres conversaciones y dos slots, llama.cpp solo procesa
   los 24-30 tokens nuevos de cada turno: el `--cache-ram 4096` de produccion guarda el
   estado de la conversacion desalojada en RAM y la restaura. **La afinidad de sesion
   no aporta nada con esta configuracion**, al menos con tres conversaciones de ~15k.
   (Con muchas mas, o mas largas, los 4 GiB de cache se llenarian: no medido.)
2. **El coste esta en el primer turno**, y ahi Gufo es **×3,6-3,8** mas rapido
   (11-12 s frente a 38-45 s con ~15k tokens), coherente con H-047/H-049.
3. En los turnos calientes los dos van en 0,3-2,2 s.

**Evidencias:** `benchmarks/h050/`.

---

## H-050b — Gufo 0.17.0 solo acepta UNA clave de API

Fecha: 2026-10-17. **Estado: confirmado.**

`gufo serve --api-key A --api-key B` arranca sin quejarse, pero **solo vale la
ultima**: con A, `/v1/models` y `/v1/chat/completions` dan 401; con B, 200; con una
clave mala o sin clave, 401 (claves ficticias, `scripts/h050b-claves.sh`). En el M5,
`/etc/llama-server/api-keys.txt` tiene dos claves: la primera la usan Hermes y
LiteLLM, la segunda otro cliente. **Con Gufo, ese segundo cliente pierde el acceso**
salvo que se ponga un proxy delante. El drop-in propuesto (`scripts/60-gufo.conf`)
pasa solo la primera.

**Evidencias:** `benchmarks/h050b/runner.txt`.

**Incidencia ajena a la prueba:** durante la ventana, el router entrego la IP de la
red cableada del M5 a otro aparato (conflicto detectado por NetworkManager a las
16:15:02, MAC de origen aleatoria) y `eno1` se quedo sin IPv4. El M5 siguio accesible
por Wi-Fi y por la tailnet, que es por donde le habla Hermes. Arreglo: reserva DHCP
de la IP para la MAC del M5 en el router.

---

## H-051 — Gufo 0.17.0 pasa a produccion (2026-10-17)

**Estado: desplegado.** Decision tomada con H-047..H-050: prefill ×3,6, primer turno
×3,7, +57 % con peticiones simultaneas, calidad 14/14 y salida determinista; empate
en generacion de un usuario.

**Como:** drop-in `scripts/60-gufo.conf` en
`/etc/systemd/system/llama-flashnext.service.d/`, instalado con
`scripts/despliega-gufo.sh`, que revierte solo a llama.cpp si en 5 min no hay
`/health` 200 y el modelo `qwen3.8-flash-next`. **La unidad conserva el nombre**
`llama-flashnext`: llama-guard, brush-server (`_liberar_ram`) y los scripts de
reparacion siguen funcionando sin tocarlos, y Hermes sigue llamando a `:8080` con el
mismo modelo y la misma clave. Imagen fijada por digest (`sha256:a3df87bc…`),
`UD-Q4_K_XL` + `mmproj-BF16` + MTP Q8_0, 2 sesiones × 262.144, cache RAM 4 GiB.

**Volver a llama.cpp:** `sudo rm /etc/systemd/system/llama-flashnext.service.d/60-gufo.conf
&& sudo systemctl daemon-reload && sudo systemctl restart llama-flashnext`.

**Trampas del despliegue:**
1. **Con `--api-key`, Gufo exige la clave tambien en `/health`** (401 sin ella). El
   primer intento se revirtio solo por eso: Gufo estaba sano a los 15 s y la
   comprobacion lo dio por muerto. La vuelta atras automatica funciono.
2. **Logs:** con el driver `journald` de podman cada linea salia duplicada; con `none`
   se perdian; con `passthrough` salen una vez. Pero podman rootless mete el
   contenedor en el cgroup del usuario, asi que **no aparecen en
   `journalctl -u llama-flashnext`**: se leen con `journalctl _COMM=gufo -f`.
3. Durante la ventana, brush-server lanzo un trabajo y paro `llama-flashnext` como
   esta programado: el contenedor se paro limpio (`podman stop` del `ExecStop`). La
   integracion con brush funciona con Gufo sin cambios.

**Pruebas de humo en produccion:**

| prueba | resultado |
|---|---|
| vision (rojo / azul) | OK / OK |
| tool calling | OK (`get_weather` → Bilbao) |
| desde el A8 por la tailnet con la clave de Hermes | HTTP 200; `17*23` → `391`, razonamiento en `reasoning_content`, 51 t/s |
| agregado con 1 / 2 / 4 peticiones | **50,3 / 87,3 / 87,8 t/s** (llama.cpp: 32 / 38 / 44) |
| guard: servicio parado → `llama-guard.sh` | rearrancado, `/health` 200 en 18 s |

**Consecuencias:** el segundo cliente de `api-keys.txt` pierde el acceso (Gufo solo
admite una clave, H-050b; el usuario lo da por bueno). Los scripts de este repo que
comprueban `:8080/health` sin clave (runners de H-045..H-050) ya no valen contra
produccion tal cual.

## H-052 — DeepSeek-V4.1-Flash (763B) corre en el Strix Halo por Strata (2026-10-25)

**Estado: logrado (prueba de concepto; no es producción).** El motor `strata-dsv41`
se compila desde fuente para `gfx1151` y mueve el modelo de 763B a **24,3 t/s** en
código y **20,2 t/s** en prosa — el rango de cuatro Radeon R9700, 3-5× un PC de
gaming. Calidad 10/12 (los 2 fallos: uno falso negativo del verificador, otro real
en una trampa de razonamiento), 0 fugas entre conversaciones, tool calling OK, y
contexto útil verificado a **128k** (aguja a 105.474 tok acierta).

**Trampa que lo bloqueaba:** con la config por defecto se atasca para siempre
(`still starting` 25 min, GTT lleno, GPU al 2 %) — el patrón de las issues #4033,
#4116 y #4117. `--mmap-experts on` no basta. La clave es **`--vram-experts 0.5`**
(por defecto 1.0 intenta residenciar ~123 GB de expertos en 124 GB de memoria
unificada). Ojo: `--resident-experts` **no existe** en el motor DeepSeek, es del
motor Qwen.

**Detalle:** `docs/H-052-deepseek-v41-flash-gfx1151.md`; evidencias en
`evidencias/h052-deepseek-20261025/`.

---

## H-053 — Qwen3.8-Flash-Next (Gufo) vs DeepSeek-V4.1-Flash (Strata), batería de calidad (2026-10-25)

**Estado: cerrado.** Misma batería de 12
pruebas con verificador objetivo (`scripts/bench-calidad-motores.py`), misma
máquina, `enable_thinking: false` y `temperature: 0` en ambos motores.

**Resultado crudo: Qwen (Gufo) 12/12 · DeepSeek (Strata) 10/12.** Los 2 fallos de
DeepSeek, con su lectura honesta:

1. **`idioma-castellano` = falso negativo del verificador.** La respuesta es
   castellano perfecto, pero `v_castellano` cuenta substrings de 7 palabras función
   fijas (` el `, ` la `, ` de `, ` que `, ` con `, ` para `, ` los `) y exige ≥3;
   ese texto solo tiene 2 (` de ` y ` para `). No es un fallo de calidad.
2. **`razonamiento-trampa` = fallo real, condicionado por el protocolo.** Responde
   `100` (correcto: 3) al clásico de 3 máquinas/3 piezas. La batería corre **sin
   CoT** (`enable_thinking: false`), que es justo la herramienta que resolvería un
   test de razonamiento; Qwen lo pasa igual sin CoT, así que el A/B es válido, pero
   el "100" no implica "DeepSeek no razona". **Re-verificado con CoT (`enable_thinking: true`, temp 0, `max_tokens` 4096):** responde `3` (correcto) en 7,11 s con 103 tokens de completion (~102 de razonamiento, 339 caracteres de `<think>`), frente a los 0,3 s de Qwen, que responde `3` sin CoT.

**Caché contaminó las 2 agujas de DeepSeek:** salieron en 0,57 s y 0,63 s para
46.574/46.567 tokens (imposible). El prompt de aguja es idéntico al de la ronda
anterior y Strata lo sirve desde su caché de conversación/reuso de prefijo. No
afecta al marcador (las 10 cortas son genuinas), pero invalida el "aguja OK" de
esta ronda. La capacidad real de aguja larga ya está en H-052 (acierto a 105k); se acepta y no se repiten esas dos.

**Detalle:** `evidencias/h053-qwen-vs-deepseek-20261025/NOTAS.md`; ficheros
`cal-qwen.jsonl` y `cal-deepseek.jsonl` en esa carpeta.

---

## H-057 — DeepSeek-V4.1-Flash por Gufo IQ1_M sustituye a Strata (2026-11-03)

**Estado: cerrado; adoptado como motor de DeepSeek a demanda.** El fork de Gufo
`franzmoca/gufo` (rama `feat/ds41`, `7549547`) con los pesos `GSQ-RCO-IQ1_M` de
ISTA-DASLab, contra Strata (H-052) en la misma máquina, greedy, sin razonamiento y
descartando la pasada fría:

- **Generación:** prosa 24,6 frente a 20,2 t/s; código 24,5 frente a 25,7 (empate); editar un
  script de 2.412 tokens **66,8 frente a 28,7** (borrador por *prompt lookup*, 97,8 % aceptado,
  sin DSpark).
- **Prefill:** 46.586 tokens en 36,6 s frente a 117,9 s (**×3,2**); primer token en frío de
  2.412 tokens 2,65 s frente a 16,52 s.
- **Calidad** (12 pruebas, `--bust-cache`): **Gufo 12/12, Strata 11/12** (Strata vuelve a caer
  sin CoT en la trampa de las 3 máquinas). No prueba que IQ1_M sea mejor; prueba que no se ve
  pérdida.
- **DSpark no cabe:** pide 118,59 GiB y hay 116,8. El bloque de sesiones es fijo (2 GiB),
  así que bajar `--context` a 32k no ayuda.
- **Servicio** `llama-ds41` en :8085 con el mismo nombre de modelo y la misma clave que Strata:
  E2E 7/7 (clave, vigía, CoT, herramientas, sin fugas) y 7 conmutaciones seguidas en 18-23 s.
  Al integrarlo salieron dos fallos de `m5-model` (Gufo pide clave en `/health`; esperaba al
  :8085 de Strata), ya corregidos.

**Detalle:** `evidencias/h057-ds41-gufo-vs-strata-20261103/NOTAS.md`.

---

## H-058 — llama-swap v269 como puerta única del M5 (2026-11-03)

**Estado: en producción.** En :8080 hay ahora llama-swap con el router `capacity`
(pool de 118 GiB) delante de Qwen, Qwen sin censura, DeepSeek-Gufo y los modelos pequeños. Al
pedir un modelo por su nombre se carga solo y se descarga lo que no quepa. Los motores grandes
siguen en sus unidades systemd y se arrancan a través de `m5-model`, así que brush-server y
llama-guard no cambian.

- Sobrecoste del proxy: ninguno medible (36 t/s por la puerta frente a 36,4 directo).
- Cambio de motor: DeepSeek 34 s, vuelta a Qwen 29 s.
- E2E 12/13 + 1 falso negativo del test, repetido a mano y OK.
- Dos fallos reales corregidos: (1) el vigía leía `/v1/models[0]` y forzaba DeepSeek cada
  10 min; ahora mira `/running`. (2) Dos clientes con modelos grandes distintos atascaban el
  cambio ~10 min; `m5-swap-stop` mata el `m5-model` a medio cargar. Tras el arreglo, la misma
  carrera responde en 34 s y 49 s.

**Detalle:** `evidencias/h058-llama-swap-puerta-unica-20261103/NOTAS.md`; scripts en `scripts/llama-swap/`.

## H-059 — Gufo 0.29.0 + kernel 7.2.15: igual o mejor, sin regresiones (2026-11-04)

**Estado: en producción.** El actualizador nocturno rechazó la 0.29.0 por un falso negativo de su
propia puerta: esperaba /health en :8080, que desde H-058 es llama-swap y responde 200 aunque Gufo
siga cargando (502 a los 10 s). Corregido: la puerta espera al backend real en loopback. Con la
puerta arreglada la 0.29.0 pasó a la primera.

- Carga real: código-cambio 41,3 → 55,4 t/s (+34 %, aceptación MTP 61 → 80 %); el resto en ruido
  (±3 %). Prosa no comparable (el corpus crece).
- Prefill +3-6 % (1.620-1.678 t/s hasta 45k); aguja 4/4.
- Concurrencia 1/2/4 igual (60,7 / 101,4 / 103,0); 0 fugas; visión y herramientas OK.
- Calidad 12/12 (antes 11/12; instrucción-negativa sigue sin darse por arreglada, una pasada).
- Batería 27 y código compilado idénticos a 0.28.1.
- Tres errores del banco declarados en `benchmarks/h059/NOTAS.md` (módulo sin copiar, batería con
  razonamiento, reanudación desde un fichero viejo).


---

## H-061 — Contexto de producción devuelto a 2 × 262.144 (2026-11-05)

**Estado: aplicado y verificado.** La unidad de Qwen (Gufo) llevaba `--context 65536` desde
el 27-oct (reescritura de `60-gufo.conf`, heredado luego por `70-tras-llama-swap.conf` en
H-058) sin hallazgo que lo justificara: H-050 se desplegó y verificó con 2 × 262.144.
Un cliente con prompt base grande recibía `HTTP 400: prompt exceeds the 65536-token context`.

- Cambio: `--context 262144` en ambos drop-ins (backups `*.bak-ctx65k-*`).
- `/slots`: `n_ctx` 262.144 en las dos sesiones.
- Aguja a mitad de un prompt de **198.126 tokens**: acierta (`ZX-4417-QD`), prefill 132 s
  (~1.500 t/s), sin OOM; RAM disponible tras la prueba 14 GiB (antes del cambio 23 GiB).
- Coste de memoria: +7 GiB usados respecto a 65k; el pool `ram: 104` de llama-swap no cambia.


---

## H-062 — Strata frente a Gufo con Qwen y DeepSeek: Gufo gana en los dos (2026-11-09)

**Estado: medido; no cambia nada en producción.** Mismo banco y misma sesión para los cuatro motores (detalle y datos en `benchmarks/h062/`).

- Lectura de prompt de ~95k tokens: qwen-gufo 1.540 t/s frente a qwen-strata 464 t/s (3,3×); ds-gufo 1.110 t/s frente a ds-strata 391 t/s (2,8×).
- Escritura: qwen-gufo 44-72 t/s frente a qwen-strata 30-45 t/s; con DeepSeek empatan en código corto (~25 t/s) y Strata pierde con contexto largo (18-23 frente a 23-24).
- Calidad: Qwen 12/12 con los dos motores; DeepSeek 10/12 con los dos (fallan las mismas dos pruebas → es el modelo, no el motor).
- La afirmación de un vídeo (32k en ~12 s con Strata) no se reproduce: aquí son 59 s.
- Strata (v0.2.12, motor Qwen 0.1.58 compilado a mano) queda instalado y apagado como reserva.


---

## H-063 — La configuración de Gufo no tiene margen; Strata v0.2.13.1 tampoco gana en DeepSeek (2026-11-10)

**Estado: medido; no cambia nada en producción.** Detalle en `benchmarks/h063/`.

- `gufo bench` en las condiciones de la tabla oficial: pp2048 1.882 t/s (publican 1.735) y tg128 con MTP 62,6 t/s (publican "hasta 117", que no se reproduce ni con su propio banco); sin MTP 30,2.
- Cuatro variantes del servidor (1 o 2 sesiones, borrador máximo 4, mínimo 3): todas dentro de ±3-4 t/s de la producción. La producción ya está en su punto.
- DeepSeek: Gufo 24 t/s estable; Strata v0.2.13.1 26 en código, 19 en prosa, 21,5 tras 10k, y lee los prompts 3,5 veces más lento. Los 31 t/s del cron eran una medida suelta.
- El cron de actualizaciones pasa a mediana de 3 pasadas con calentamiento y umbral 0,92.

## H-064 — Gufo 0.34.0 neutro frente a 0.30.0; banco de código arreglado tras `hermes update` (2026-11-12)

**Estado: medido; 0.34.0 se queda en producción.** Detalle en `benchmarks/h064-gufo-0340-20261112/`.

- Carga real, contexto, aguja, celdas x3 y batería 27: todo dentro del 1-2 % de 0.30.0; aceptaciones MTP idénticas al dígito.
- Calidad 11/12: `instruccion-negativa` falla 2 de 4 tomas con prefijo (ya visto en H-054/H-056): celda sensible, no regresión.
- Concurrencia 2: 90,3 -> 86,2 t/s (0.29.0 daba 101,4). Una pasada; hipótesis abierta.
- Error del banco: el bind mount de node_modules quedó apuntando a una carpeta borrada por `hermes update` y dio un "NO COMPILA" falso. `verifica-codigo.py` ahora lo detecta y remonta.

## H-065 — Kernel 7.3.3 neutro en generación (2026-11-15)

**Estado: medido solo en generación; prefill sin medir.**

- Fedora instaló `kernel-7.3.3-200.fc44` el 2026-11-12 (antes 7.2.15) y la máquina arrancó con él. Mesa 26.2.6, linux-firmware 20261019.
- Misma medida que la puerta nocturna de actualizaciones (Gufo 0.34.0, Qwen3.8-Flash-Next, greedy, 1 pasada de calentamiento + mediana de 3): **74,9 t/s** (74,1/74,9/75,0, 234 tokens, `finish=stop`). Con 7.2.15 la puerta dio 74,9 (74,3/74,9/75,0).
- Mesa no interviene en este número: Gufo corre sobre ROCm/HIP dentro de su contenedor.
- Sin medir: prefill largo, aguja y batería de calidad con el kernel nuevo.

## H-066 — Strata v0.2.14 ya no trae DeepSeek (2026-11-16)

**Estado: verificado en el código de upstream.**

- La puerta nocturna rechazó v0.2.14.1 con `ninja: error: unknown target 'strata-dsv41'`. No es un fallo de compilación: upstream retiró el motor DeepSeek V4.1 Flash entero ("DeepSeek out", commit e5806740a, 11-nov-2026; `src/dsv41` pasa de 184 ficheros a 0).
- Rollback automático correcto: código en v0.2.13.1 y binario idéntico al respaldo (`cmp`).
- La puerta solo considera ya las versiones < v0.2.14 para `strata-dsv41`, que queda congelado en v0.2.13.1. DeepSeek en producción sigue siendo Gufo IQ1_M (H-057), así que no se pierde nada en uso.

## H-067 — Gufo 0.36.0 + kernel 7.3.4 + Mesa 26.2.7: igual o mejor, y la sombra de concurrencia 2 desaparece (2026-11-25)

**Estado: medido con la ronda completa; 0.36.0 se queda en producción.** Detalle en `benchmarks/h067-gufo-0360-20261125/`.

- Puerta nocturna: 0.34.0 → 0.35.0 (75,0 → 76,8 t/s) y 0.35.0 → 0.36.0 (77,2 → 76,9). Tras actualizar el SO el 25-nov: 77,0.
- Carga real: igual o mejor en las 6 tareas (codigo-cambio 54,3 → 58,7; json-extrae 89,2 → 95,2); aceptación MTP igual (±1 punto).
- Concurrencia 2 repetida x3: 106,1 / 107,6 / 109,2 t/s (0.34.0: 86,2; 0.29.0: 101,4). Concurrencia 4: ~92 → ~107. Sombra de H-060/H-064 cerrada.
- Contexto hasta 45k: prefill 1.570-1.687 t/s, aguja 4/4; celdas x3 4/4; batería 27 tg 55,0 / pp 382,9; código 4 pasan + 2 compilan.
- Calidad 11/12: la misma celda sensible (`instruccion-negativa` con prefijo).
- Cambian motor, kernel y Mesa a la vez: la mejora no se atribuye a una sola capa.

## H-068 — DFlash2 no aplica a Flash-Next: Gufo 0.39.0 solo admite MTP en este MoE (2026-12-03)

**Estado: verificado en vivo contra Gufo 0.39.0 (producción); hallazgo negativo que cierra la vía.**

- Gufo 0.39.0 añade el drafter `--speculative dflash2 --dflash-model` (incoai, ~362 MB Q4_K_M). Sus propias cifras en Strix Halo lo dan mejor que MTP en monousuario (+5,4 % greedy, +11 % muestreo) y en concurrencia (+10-22 %), pero peor en turnos de seguimiento que rehacen la respuesta (−4 %) y en copias literales largas (−4,3 %). Ese perfil hacía interesante medirlo en producción.
- Al lanzar `--speculative dflash2` con los pesos de producción (UD-Q4_K_XL, MoE), Gufo lo rechaza en la carga con el error literal: `Qwen3.8-Flash-Next HTTP models support only MTP speculative decoding`. El drafter DFlash2 solo lo acepta el denso Qwen3.8-27B.
- Conclusión: en el MoE de producción el único drafter posible sigue siendo MTP (ya desplegado desde H-035/H-049). No hay margen por esta vía; el drafter DFlash2 descargado se borró del M5.
- Producción restaurada a MTP y verificada tras la prueba (chat real: respuesta correcta, `finish=stop`).

## H-069 — Caché de contexto en disco: el chat multi-turno pasa de ~30 s a ~0,5 s hasta el primer token, y sobrevive a reinicios (2026-12-03)
- Pregunta: con `--cache-ram-bytes 4 GiB` (fijado en H-049), ¿se pierde el estado de las conversaciones largas cuando se turnan en las 2 sesiones de Gufo? ¿Lo arregla subir a 8 GiB o añadir `--cache-disk`?
- Prueba (`scripts/h069-campana.sh` + `scripts/h069-cache-multiturno.py`): 4 conversaciones con un prompt de sistema de ~45-52k tokens (trozos del propio repo), 4 rondas A,B,C,D con pregunta y respuesta cortas (greedy, sin razonar), y después reinicio del servidor y una vuelta más. Métricas de `usage.gufo` (ttft_ms, reuse, cached_tokens). Gufo 0.39.0, Flash-Next UD-Q4_K_XL + MTP, mismo ExecStart que producción salvo los parámetros de caché (comprobado con diff). 80 peticiones, 0 errores. Datos en `benchmarks/h069-cache-multiturno-20261203/`.
- Resultados (TTFT mediano de los turnos 1-3; fase tras reinicio aparte):

| brazo | RAM | disco | turnos 1-3 | tras reinicio | arranque |
|---|---|---|---|---|---|
| A (producción anterior) | 4 GiB | no | 30,8 s (12/12 sin reutilizar) | 31,0 s | 21,6 s |
| B | 8 GiB | no | 11,3 s (fallos en t1-t2, estable desde t3) | 31,1 s | 19,8 s |
| C | 4 GiB | 32 GiB | 0,55 s (11 disco + 1 RAM) | 0,51 s | 67,7 s |
| D | 8 GiB | 32 GiB | 0,45 s | 0,59 s | 68,8 s |

- Lectura: con 4 GiB el presupuesto cubre 138.934 tokens (aviso `ram_budget_below_context` de Gufo: haría falta ~7,4 GiB para 262k), así que dos conversaciones de 50k ya no caben y cada turno rehace el prefill entero (~30 s a ~1.650 t/s). 8 GiB en RAM ayuda solo a partir de la 3ª ronda y no sobrevive a reinicios. El disco da la reutilización desde el primer turno de vuelta y **sobrevive al reinicio** (y por tanto a los cambios de modelo de llama-swap). Restaurar ~50k tokens de disco cuesta 0,4-0,6 s.
- C ≈ D en TTFT; D gasta ~2 GB más de RAM del host (mínimo libre 14,8 vs 16,8 GB). Se elige C: **RAM 4 GiB (sin cambios) + `--cache-disk /cache --cache-disk-bytes 32 GiB`**.
- Coste medido: el arranque pasa de ~21 s a ~68-70 s con la caché de disco activa, incluso con el directorio vacío (causa no investigada). `m5-model` esperaba 120 s → se amplía a 180 s. `healthCheckTimeout` de llama-swap es 900 s: sin cambios. Disco: ~13-14 GB para 4 conversaciones de 50k; tope 32 GiB sobre 329 GB libres en /models. El NVMe lleva 2,90 TB escritos y 0 % de desgaste: vigilar `smartctl -A` (Data Units Written) en el informe semanal.
- Trampa (dos intentos fallidos): Gufo corre en podman rootless con uid 1000 **dentro** del contenedor, que en el host es un subuid. Con el directorio de root o de lasso falla la carga con `invalid cache ownership lock in /cache`. Arreglo: `chown lasso` y después `podman unshare chown 1000:1000 <dir>` como lasso. Además el chequeo de salud de la campaña colgaba sin `curl -m`.
- Producción (19:05): drop-ins `60-gufo.conf` y `70-tras-llama-swap.conf` con `-v /models/cache/gufo:/cache:rw` y los flags de disco (backups `*.bak-h069-20261203-1904`), `m5-model` con espera de 60×3 s (backup `.bak-h069-*`). Verificado en producción: arranque 69 s, 2 conversaciones de ~52k → t1 0,2 s (`live`); reinicio → t2 0,66/0,54 s con `reuse=disk`; chat por llama-swap :8080 con clave responde (`Azul`, `finish=stop`). Rollback: restaurar los `.bak-h069-*` + `daemon-reload` + `restart`.

