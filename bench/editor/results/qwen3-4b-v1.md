## Resumen

| Métrica | Valor |
|---|---|
| Ediciones válidas a la primera | 24/30 (80 %) |
| Reparadas (cambiaba palabras; se restauran) | 5 |
| Sin editar (se pega lo dictado) | 1 |
| Errores del modelo | 0 |
| Casos con borrados indebidos | 7 (20 palabras) |
| Palabras que debía quitar y dejó | 17 de 55 |
| Listas correctas | 4/6 (66 %) |
| Listas inventadas | 1 |
| Párrafos correctos | 3/4 (75 %) |
| Textos limpios que no tocó | 4/6 (66 %) |
| Parecido medio con el esperado | 92 % |
| Latencia mediana / p90 | 895 ms / 1560 ms |

Métricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.

## Por caso

| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |
|---|---|---|---|---|---|---|---|
| es_lista_compra | ✓ | así que |  | 5/5 | 1/1 | 1178 | 90 % |
| es_correccion | ✓ |  |  | 0/0 | 1/1 | 744 | 100 % |
| es_muletillas_prompt | ✓ |  | vale | 0/0 | 1/1 | 1110 | 95 % |
| es_sin_cambios | ✓ | que |  | 0/0 | 1/1 | 933 | 96 % |
| es_corto | ✓ |  |  | 0/0 | 1/1 | 372 | 100 % |
| es_cita_correccion | ✗ sin editar (removes too much (53 %)) |  |  | 0/0 | 1/1 | 649 | 97 % |
| es_pasos | ✓ | primero segundo tercero |  | 3/3 | 1/1 | 1533 | 86 % |
| es_email | ✓ |  |  | 0/0 | 3/3 | 1632 | 98 % |
| es_cambio_tema | ✓ | por otro lado |  | 0/0 | 2/2 | 1560 | 92 % |
| es_repeticion | ✓ |  |  | 0/0 | 1/1 | 757 | 100 % |
| es_palabrota_enfasis | ✓ |  | hostia | 0/0 | 1/1 | 675 | 85 % |
| es_palabrota_cita | ✓ |  |  | 0/0 | 1/1 | 931 | 100 % |
| ca_muletillas | ✓ |  |  | 0/0 | 1/1 | 1041 | 98 % |
| ca_correccio | ✓ |  |  | 0/0 | 1/1 | 564 | 100 % |
| ca_llista | ✓ |  |  | 4/4 | 1/1 | 859 | 100 % |
| en_fillers | reparada (a word is not in the dictation) | i want to | so know | 0/0 | 1/1 | 898 | 81 % |
| en_list | ✓ |  |  | 3/3 | 1/1 | 732 | 100 % |
| en_correction | ✓ |  | monday sorry i mean | 0/0 | 1/1 | 669 | 65 % |
| mezcla_commit | ✓ | y |  | 0/0 | 1/1 | 776 | 93 % |
| es_numeros | ✓ |  |  | 0/0 | 1/1 | 966 | 100 % |
| es_pregunta | ✓ |  |  | 0/0 | 1/1 | 731 | 100 % |
| es_ideas_parrafos | ✓ | luego pero eso lo dejamos para después |  | 0/0 | 2/2 | 1729 | 85 % |
| es_tareas | ✓ |  |  | 0/4 | 1/1 | 1020 | 88 % |
| es_dos_cosas | ✓ |  |  | 0/0 | 1/1 | 501 | 100 % |
| es_lista_y_frase | ✓ |  | y | 0/3 | 1/2 | 731 | 89 % |
| es_arranque | ✓ |  | eh bueno nada que | 0/0 | 1/1 | 726 | 65 % |
| es_correccion_cifra | reparada (a word is not in the dictation) |  |  | 0/0 | 1/1 | 814 | 100 % |
| es_tecnico | reparada (adds words) |  | o sea | 2/0 | 1/1 | 1131 | 86 % |
| ca_es_mezcla | reparada (a word is not in the dictation) |  | doncs eh | 0/0 | 1/1 | 895 | 86 % |
| es_limpio_email | reparada (adds words) |  |  | 0/0 | 2/1 | 1246 | 98 % |
