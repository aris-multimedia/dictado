## Resumen

| Métrica | Valor |
|---|---|
| Ediciones válidas a la primera | 28/30 (93 %) |
| Reparadas (cambiaba palabras; se restauran) | 2 |
| Sin editar (se pega lo dictado) | 0 |
| Errores del modelo | 0 |
| Casos con borrados indebidos | 4 (9 palabras) |
| Palabras que debía quitar y dejó | 11 de 55 |
| Listas correctas | 4/6 (66 %) |
| Listas inventadas | 0 |
| Párrafos correctos | 1/4 (25 %) |
| Textos limpios que no tocó | 5/6 (83 %) |
| Parecido medio con el esperado | 95 % |
| Latencia mediana / p90 | 943 ms / 1465 ms |

Métricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.

## Por caso

| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |
|---|---|---|---|---|---|---|---|
| es_lista_compra | ✓ |  |  | 5/5 | 1/1 | 1121 | 100 % |
| es_correccion | ✓ |  |  | 0/0 | 1/1 | 818 | 100 % |
| es_muletillas_prompt | ✓ | que |  | 0/0 | 1/1 | 1134 | 95 % |
| es_sin_cambios | ✓ | que |  | 0/0 | 1/1 | 984 | 96 % |
| es_corto | ✓ |  |  | 0/0 | 1/1 | 405 | 100 % |
| es_cita_correccion | ✓ | eso quiero que lo |  | 0/0 | 1/1 | 710 | 72 % |
| es_pasos | ✓ | primero segundo tercero |  | 3/3 | 2/1 | 1465 | 86 % |
| es_email | ✓ |  |  | 0/0 | 4/3 | 1460 | 100 % |
| es_cambio_tema | ✓ |  |  | 0/0 | 2/2 | 1690 | 100 % |
| es_repeticion | reparada (a word is not in the dictation) |  |  | 0/0 | 1/1 | 880 | 97 % |
| es_palabrota_enfasis | ✓ |  | hostia | 0/0 | 1/1 | 692 | 85 % |
| es_palabrota_cita | ✓ |  |  | 0/0 | 1/1 | 943 | 100 % |
| ca_muletillas | ✓ |  |  | 0/0 | 1/1 | 1211 | 98 % |
| ca_correccio | ✓ |  |  | 0/0 | 1/1 | 674 | 100 % |
| ca_llista | ✓ |  |  | 4/4 | 1/1 | 944 | 100 % |
| en_fillers | ✓ |  | basically | 0/0 | 1/1 | 1045 | 91 % |
| en_list | ✓ |  | and | 0/3 | 1/1 | 761 | 88 % |
| en_correction | ✓ |  |  | 0/0 | 1/1 | 611 | 100 % |
| mezcla_commit | ✓ |  |  | 0/0 | 1/1 | 933 | 97 % |
| es_numeros | ✓ |  |  | 0/0 | 1/1 | 1040 | 100 % |
| es_pregunta | ✓ |  | o sea | 0/0 | 1/1 | 796 | 89 % |
| es_ideas_parrafos | ✓ |  |  | 0/0 | 1/2 | 1824 | 100 % |
| es_tareas | ✓ |  |  | 4/4 | 1/1 | 967 | 100 % |
| es_dos_cosas | ✓ |  |  | 0/0 | 1/1 | 535 | 100 % |
| es_lista_y_frase | ✓ |  | y | 0/3 | 1/2 | 703 | 89 % |
| es_arranque | ✓ |  | nada que | 0/0 | 1/1 | 647 | 80 % |
| es_correccion_cifra | ✓ |  |  | 0/0 | 1/1 | 717 | 100 % |
| es_tecnico | reparada (a word is not in the dictation) |  | o sea | 0/0 | 1/1 | 1097 | 91 % |
| ca_es_mezcla | ✓ |  | doncs | 0/0 | 1/1 | 871 | 90 % |
| es_limpio_email | ✓ |  |  | 0/0 | 2/1 | 1063 | 100 % |
