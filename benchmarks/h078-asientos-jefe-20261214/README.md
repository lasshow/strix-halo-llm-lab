# H-078 · Asientos del M5 con jefe en la nube: Qwen4 local aprueba a la primera encargos reales de PCB

Fecha: 14-dic-2026. Proyecto: placa propia en KiCad 10 (4 capas, 124 piezas, repo privado).

## Montaje
- **Jefe** (gpt-6.3-astra, razonamiento alto, por suscripción): lee el punto del gate EMC/DFM, mide la
  placa con kicad-cli/pcbnew, escribe el BRIEF con criterio numérico, los hitos, el oráculo
  (`comprueba.sh`) y el JUEZ, y **demuestra que la solución existe** en una copia limpia antes de soltarlo
  (oráculo negativo = exit 1 sobre main, positivo = exit 0 sobre su ensayo). No hace commits.
- **Agente**: Qwen4-35B-A3B UD-Q4_K_XL en Gufo 0.42 + DFlash2, servido por el M5, dos asientos fijos
  (`--sessions 2`), opencode, un worktree por encargo.
- **Juez**: re-ejecuta el oráculo tras cada iteración (CONSERVAR / DESHACER / ENTORNO), tope 3
  iteraciones, guarda la salida del oráculo y se la pasa a la iteración siguiente.
- **Verificación independiente**: el orquestador vuelve a ejecutar el oráculo sobre el HEAD de la rama
  antes de abrir y fusionar la PR. Cada oráculo exige además que no vuelvan los puntos anteriores.

## Resultados (resultados.csv)
| Encargo | Jefe | Agente | Iteración | Empujones | Min agente |
|---|---|---|---|---|---|
| M8 fiduciales | ninguno | Qwen4 | 3/3 | — | ~120 |
| M1 vías GND | Astra (8 min) | Qwen4 | 1/3 | 1 | 23 |
| M5 29 vías EP | Astra (10 min) | Qwen4 | 1/3 | 0 | 14 |
| M10 serigrafía | Astra (7 min) | Qwen4 | 1/3 | 0 | 8 |
| M6 mueve 4 piezas + re-enruta | Astra (14 min) | Qwen4 | 1/3 | 1 | 24 |
| M6 (control) | el mismo | Claude Opus 5 | 1/3 | 0 | 5 |

## Lo que se concluye (medido)
- Sin jefe, el agente local tardó 3 iteraciones y ~2 h en un encargo sencillo. Con el jefe preparando
  el encargo, **4 de 4 aprobados en la primera iteración**, el más difícil (mover piezas y re-enrutar)
  incluido.
- Control M6: Opus 5 en la nube lo hizo ~5x más rápido (5 vs 24 min) y la placa resultante es
  **idéntica** a la de Qwen4 (1193 pistas, 358 vías, 2036,96 mm de cobre; mismas distancias). Con un
  encargo bien preparado, el modelo del agente cambia el tiempo, no el resultado.
- Reparto de coste: el trabajo caro (medir, decidir, demostrar) lo hace el jefe una vez, ~110-150k
  tokens por encargo; la ejecución, iteraciones incluidas, sale gratis en el M5.

## Límites (no vender como hecho)
- 4 encargos con jefe y 1 control: muestra pequeña, una sola placa, un solo dominio (PCB).
- El jefe dejó en su ensayo una solución demostrada: el agente reproduce un plan, no lo inventa. Las
  placas idénticas de Qwen4 y Opus indican justo eso.
- Nada de esto está medido en placa real (solo DRC, oráculo y pruebas del repo).
