## Resumen

| Métrica | Valor |
|---|---|
| Ediciones válidas a la primera | 27/30 (90 %) |
| Reparadas (cambiaba palabras; se restauran) | 3 |
| Sin editar (se pega lo dictado) | 0 |
| Errores del modelo | 0 |
| Casos con borrados indebidos | 5 (16 palabras) |
| Palabras que debía quitar y dejó | 33 de 55 |
| Listas correctas | 2/6 (33 %) |
| Listas inventadas | 6 |
| Párrafos correctos | 0/4 (0 %) |
| Textos limpios que no tocó | 4/6 (66 %) |
| Parecido medio con el esperado | 87 % |
| Latencia mediana / p90 | 423 ms / 742 ms |

Métricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.

## Por caso

| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |
|---|---|---|---|---|---|---|---|
| es_lista_compra | ✓ |  | y | 0/5 | 1/1 | 435 | 90 % |
| es_correccion | ✓ |  |  | 0/0 | 1/1 | 369 | 100 % |
| es_muletillas_prompt | ✓ |  | vale | 0/0 | 1/1 | 540 | 93 % |
| es_sin_cambios | ✓ |  |  | 1/0 | 1/1 | 459 | 98 % |
| es_corto | ✓ |  |  | 0/0 | 1/1 | 185 | 100 % |
| es_cita_correccion | ✓ | cuando digo ah |  | 1/0 | 1/1 | 326 | 72 % |
| es_pasos | ✓ | primero segundo tercero |  | 3/3 | 1/1 | 666 | 86 % |
| es_email | ✓ |  |  | 0/0 | 4/3 | 664 | 100 % |
| es_cambio_tema | ✓ |  |  | 0/0 | 1/2 | 742 | 100 % |
| es_repeticion | ✓ |  |  | 1/0 | 1/1 | 358 | 97 % |
| es_palabrota_enfasis | ✓ |  | hostia | 0/0 | 1/1 | 319 | 85 % |
| es_palabrota_cita | ✓ |  |  | 0/0 | 1/1 | 423 | 100 % |
| ca_muletillas | ✓ |  | doncs eh saps | 0/0 | 1/1 | 551 | 85 % |
| ca_correccio | ✓ |  | sis no millor a les | 0/0 | 1/1 | 367 | 59 % |
| ca_llista | ✓ |  | i | 0/4 | 1/1 | 428 | 85 % |
| en_fillers | reparada (a word is not in the dictation) | i want to the | know | 1/0 | 1/1 | 393 | 76 % |
| en_list | ✓ | the release needs three things |  | 3/3 | 1/1 | 288 | 54 % |
| en_correction | ✓ |  | monday sorry i mean | 0/0 | 1/1 | 328 | 65 % |
| mezcla_commit | ✓ | y |  | 2/0 | 1/1 | 414 | 92 % |
| es_numeros | ✓ |  |  | 0/0 | 1/1 | 465 | 100 % |
| es_pregunta | ✓ |  | o sea | 0/0 | 1/1 | 357 | 89 % |
| es_ideas_parrafos | ✓ |  | vale | 0/0 | 1/2 | 886 | 97 % |
| es_tareas | ✓ |  | y | 0/4 | 1/1 | 397 | 91 % |
| es_dos_cosas | ✓ |  |  | 0/0 | 1/1 | 262 | 100 % |
| es_lista_y_frase | ✓ |  | y | 1/3 | 1/2 | 356 | 86 % |
| es_arranque | ✓ |  | eh bueno nada que | 0/0 | 1/1 | 348 | 65 % |
| es_correccion_cifra | ✓ |  | 000 perdón 3 | 0/0 | 1/1 | 433 | 77 % |
| es_tecnico | ✓ |  | o sea | 1/0 | 1/1 | 452 | 87 % |
| ca_es_mezcla | reparada (a word is not in the dictation) |  | doncs eh | 0/0 | 1/1 | 424 | 84 % |
| es_limpio_email | reparada (adds words) |  |  | 0/0 | 1/1 | 796 | 98 % |
