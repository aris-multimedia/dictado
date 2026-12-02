## Resumen

| Métrica | Valor |
|---|---|
| Ediciones válidas a la primera | 18/30 (60 %) |
| Reparadas (cambiaba palabras; se restauran) | 12 |
| Sin editar (se pega lo dictado) | 0 |
| Errores del modelo | 0 |
| Casos con borrados indebidos | 7 (15 palabras) |
| Palabras que debía quitar y dejó | 20 de 55 |
| Listas correctas | 3/6 (50 %) |
| Listas inventadas | 4 |
| Párrafos correctos | 3/4 (75 %) |
| Textos limpios que no tocó | 4/6 (66 %) |
| Parecido medio con el esperado | 91 % |
| Latencia mediana / p90 | 749 ms / 1259 ms |

Métricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.

## Por caso

| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |
|---|---|---|---|---|---|---|---|
| es_lista_compra | ✓ | así que tengo que comprar |  | 5/5 | 2/1 | 894 | 77 % |
| es_correccion | ✓ |  |  | 0/0 | 1/1 | 655 | 100 % |
| es_muletillas_prompt | reparada (adds words) |  | vale sabes | 1/0 | 2/1 | 1073 | 88 % |
| es_sin_cambios | reparada (adds words) | que |  | 0/0 | 1/1 | 1006 | 95 % |
| es_corto | ✓ |  |  | 0/0 | 1/1 | 404 | 100 % |
| es_cita_correccion | ✓ | eso |  | 0/0 | 1/1 | 665 | 93 % |
| es_pasos | ✓ | primero segundo tercero |  | 3/3 | 2/1 | 1028 | 86 % |
| es_email | ✓ |  |  | 1/0 | 4/3 | 1259 | 99 % |
| es_cambio_tema | reparada (adds words) |  |  | 0/0 | 2/2 | 2017 | 100 % |
| es_repeticion | reparada (a word is not in the dictation) |  |  | 1/0 | 2/1 | 730 | 96 % |
| es_palabrota_enfasis | ✓ |  | hostia | 0/0 | 1/1 | 550 | 85 % |
| es_palabrota_cita | ✓ |  |  | 0/0 | 1/1 | 784 | 95 % |
| ca_muletillas | reparada (a word is not in the dictation) |  | saps | 0/0 | 1/1 | 856 | 94 % |
| ca_correccio | reparada (a word is not in the dictation) |  | sis no millor a les | 0/0 | 1/1 | 731 | 59 % |
| ca_llista | reparada (adds words) |  | i | 0/4 | 1/1 | 979 | 85 % |
| en_fillers | reparada (adds words) |  | so | 0/0 | 1/1 | 1019 | 96 % |
| en_list | ✓ | three things |  | 3/3 | 1/1 | 668 | 83 % |
| en_correction | ✓ |  |  | 0/0 | 1/1 | 511 | 100 % |
| mezcla_commit | ✓ | y luego |  | 1/0 | 2/1 | 621 | 88 % |
| es_numeros | reparada (adds words) |  |  | 0/0 | 1/1 | 1095 | 100 % |
| es_pregunta | ✓ |  |  | 0/0 | 1/1 | 628 | 100 % |
| es_ideas_parrafos | ✓ | se |  | 0/0 | 2/2 | 1303 | 98 % |
| es_tareas | ✓ |  |  | 3/4 | 2/1 | 727 | 96 % |
| es_dos_cosas | ✓ |  |  | 0/0 | 1/1 | 438 | 100 % |
| es_lista_y_frase | ✓ |  | y | 0/3 | 2/2 | 612 | 89 % |
| es_arranque | reparada (a word is not in the dictation) |  | eh bueno nada que | 0/0 | 1/1 | 521 | 69 % |
| es_correccion_cifra | reparada (adds words) |  | 000 perdón 3 | 0/0 | 1/1 | 878 | 80 % |
| es_tecnico | ✓ |  |  | 0/0 | 1/1 | 749 | 100 % |
| ca_es_mezcla | ✓ |  | doncs | 0/0 | 1/1 | 721 | 90 % |
| es_limpio_email | reparada (adds words) |  |  | 0/0 | 1/1 | 961 | 100 % |
