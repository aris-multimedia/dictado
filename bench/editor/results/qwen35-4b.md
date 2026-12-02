## Resumen

| Métrica | Valor |
|---|---|
| Ediciones válidas a la primera | 28/30 (93 %) |
| Reparadas (cambiaba palabras; se restauran) | 2 |
| Sin editar (se pega lo dictado) | 0 |
| Errores del modelo | 0 |
| Casos con borrados indebidos | 5 (10 palabras) |
| Palabras que debía quitar y dejó | 15 de 55 |
| Listas correctas | 4/6 (66 %) |
| Listas inventadas | 0 |
| Párrafos correctos | 0/4 (0 %) |
| Textos limpios que no tocó | 5/6 (83 %) |
| Parecido medio con el esperado | 94 % |
| Latencia mediana / p90 | 956 ms / 1490 ms |

Métricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.

## Por caso

| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |
|---|---|---|---|---|---|---|---|
| es_lista_compra | ✓ |  |  | 5/5 | 1/1 | 1173 | 100 % |
| es_correccion | ✓ | oye |  | 0/0 | 1/1 | 762 | 90 % |
| es_muletillas_prompt | ✓ | que |  | 0/0 | 1/1 | 1064 | 96 % |
| es_sin_cambios | ✓ | que |  | 0/0 | 1/1 | 1005 | 96 % |
| es_corto | ✓ |  |  | 0/0 | 1/1 | 447 | 100 % |
| es_cita_correccion | ✓ | eso quiero que lo |  | 0/0 | 1/1 | 772 | 72 % |
| es_pasos | ✓ | primero segundo tercero |  | 3/3 | 2/1 | 1490 | 86 % |
| es_email | ✓ |  |  | 0/0 | 4/3 | 1483 | 100 % |
| es_cambio_tema | ✓ |  |  | 0/0 | 1/2 | 1662 | 100 % |
| es_repeticion | reparada (a word is not in the dictation) |  |  | 0/0 | 1/1 | 821 | 97 % |
| es_palabrota_enfasis | ✓ |  | hostia | 0/0 | 1/1 | 727 | 85 % |
| es_palabrota_cita | ✓ |  |  | 0/0 | 1/1 | 956 | 100 % |
| ca_muletillas | ✓ |  |  | 0/0 | 1/1 | 1081 | 98 % |
| ca_correccio | ✓ |  |  | 0/0 | 1/1 | 656 | 100 % |
| ca_llista | ✓ |  |  | 4/4 | 1/1 | 981 | 100 % |
| en_fillers | ✓ |  | so um basically you know | 0/0 | 1/1 | 1300 | 79 % |
| en_list | ✓ |  | and | 0/3 | 1/1 | 829 | 88 % |
| en_correction | ✓ |  |  | 0/0 | 1/1 | 632 | 100 % |
| mezcla_commit | ✓ |  |  | 0/0 | 1/1 | 903 | 97 % |
| es_numeros | ✓ |  |  | 0/0 | 1/1 | 1068 | 100 % |
| es_pregunta | ✓ |  | o sea | 0/0 | 1/1 | 821 | 89 % |
| es_ideas_parrafos | ✓ |  |  | 0/0 | 1/2 | 1913 | 99 % |
| es_tareas | ✓ |  |  | 4/4 | 1/1 | 1033 | 100 % |
| es_dos_cosas | ✓ |  |  | 0/0 | 1/1 | 568 | 100 % |
| es_lista_y_frase | ✓ |  | y | 0/3 | 1/2 | 747 | 89 % |
| es_arranque | ✓ |  | nada que | 0/0 | 1/1 | 684 | 80 % |
| es_correccion_cifra | ✓ |  |  | 0/0 | 1/1 | 749 | 100 % |
| es_tecnico | reparada (a word is not in the dictation) |  | o sea | 0/0 | 1/1 | 1067 | 91 % |
| ca_es_mezcla | ✓ |  | doncs | 0/0 | 1/1 | 918 | 90 % |
| es_limpio_email | ✓ |  |  | 0/0 | 2/1 | 1138 | 100 % |
