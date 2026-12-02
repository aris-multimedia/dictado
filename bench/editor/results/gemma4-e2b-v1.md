## Resumen

| Métrica | Valor |
|---|---|
| Ediciones válidas a la primera | 27/30 (90 %) |
| Reparadas (cambiaba palabras; se restauran) | 3 |
| Sin editar (se pega lo dictado) | 0 |
| Errores del modelo | 0 |
| Casos con borrados indebidos | 4 (15 palabras) |
| Palabras que debía quitar y dejó | 15 de 55 |
| Listas correctas | 1/6 (16 %) |
| Listas inventadas | 0 |
| Párrafos correctos | 1/4 (25 %) |
| Textos limpios que no tocó | 5/6 (83 %) |
| Parecido medio con el esperado | 91 % |
| Latencia mediana / p90 | 402 ms / 741 ms |

Métricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.

## Por caso

| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |
|---|---|---|---|---|---|---|---|
| es_lista_compra | ✓ |  | y | 0/5 | 1/1 | 539 | 90 % |
| es_correccion | ✓ | oye |  | 0/0 | 1/1 | 292 | 90 % |
| es_muletillas_prompt | ✓ | lo que quiero es que que |  | 0/0 | 1/1 | 591 | 75 % |
| es_sin_cambios | ✓ |  |  | 0/0 | 1/1 | 468 | 100 % |
| es_corto | ✓ |  |  | 0/0 | 1/1 | 116 | 100 % |
| es_cita_correccion | ✓ | cuando digo ah no perdona |  | 0/0 | 1/1 | 210 | 54 % |
| es_pasos | ✓ | primero segundo tercero |  | 3/3 | 1/1 | 741 | 86 % |
| es_email | ✓ |  |  | 0/0 | 3/3 | 739 | 99 % |
| es_cambio_tema | ✓ |  |  | 0/0 | 1/2 | 854 | 100 % |
| es_repeticion | ✓ |  |  | 0/0 | 1/1 | 347 | 100 % |
| es_palabrota_enfasis | ✓ |  | hostia | 0/0 | 1/1 | 331 | 85 % |
| es_palabrota_cita | ✓ |  |  | 0/0 | 1/1 | 421 | 97 % |
| ca_muletillas | reparada (a word is not in the dictation) |  | doncs eh saps | 0/0 | 1/1 | 448 | 83 % |
| ca_correccio | ✓ |  | sis no millor a les | 0/0 | 1/1 | 371 | 59 % |
| ca_llista | reparada (a word is not in the dictation) |  | i | 0/4 | 1/1 | 269 | 85 % |
| en_fillers | ✓ |  |  | 0/0 | 1/1 | 479 | 100 % |
| en_list | ✓ |  | and | 0/3 | 1/1 | 692 | 88 % |
| en_correction | ✓ |  |  | 0/0 | 1/1 | 250 | 97 % |
| mezcla_commit | ✓ |  |  | 0/0 | 1/1 | 358 | 96 % |
| es_numeros | ✓ |  |  | 0/0 | 1/1 | 519 | 100 % |
| es_pregunta | ✓ |  |  | 0/0 | 1/1 | 334 | 100 % |
| es_ideas_parrafos | ✓ |  |  | 0/0 | 1/2 | 1000 | 100 % |
| es_tareas | ✓ |  | y | 0/4 | 1/1 | 402 | 91 % |
| es_dos_cosas | ✓ |  |  | 0/0 | 1/1 | 199 | 100 % |
| es_lista_y_frase | ✓ |  | y | 0/3 | 1/2 | 294 | 89 % |
| es_arranque | ✓ |  |  | 0/0 | 1/1 | 206 | 100 % |
| es_correccion_cifra | ✓ |  |  | 0/0 | 1/1 | 299 | 100 % |
| es_tecnico | ✓ |  |  | 0/0 | 1/1 | 433 | 98 % |
| ca_es_mezcla | reparada (a word is not in the dictation) |  | doncs | 0/0 | 1/1 | 311 | 86 % |
| es_limpio_email | ✓ |  |  | 0/0 | 1/1 | 519 | 100 % |
