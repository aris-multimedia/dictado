## Resumen

| Métrica | Valor |
|---|---|
| Ediciones válidas a la primera | 21/30 (70 %) |
| Reparadas (cambiaba palabras; se restauran) | 9 |
| Sin editar (se pega lo dictado) | 0 |
| Errores del modelo | 0 |
| Casos con borrados indebidos | 6 (17 palabras) |
| Palabras que debía quitar y dejó | 17 de 55 |
| Listas correctas | 4/6 (66 %) |
| Listas inventadas | 2 |
| Párrafos correctos | 3/4 (75 %) |
| Textos limpios que no tocó | 3/6 (50 %) |
| Parecido medio con el esperado | 92 % |
| Latencia mediana / p90 | 799 ms / 1185 ms |

Métricas de borrado, listas, párrafos y parecido: sobre el texto que se pegaría.

## Por caso

| Caso | Resultado | Quitó de más | Dejó | Lista | Párrafos | ms | Parecido |
|---|---|---|---|---|---|---|---|
| es_lista_compra | ✓ |  |  | 5/5 | 1/1 | 1090 | 100 % |
| es_correccion | ✓ |  |  | 0/0 | 1/1 | 716 | 100 % |
| es_muletillas_prompt | reparada (adds words) |  | vale sabes | 1/0 | 2/1 | 1072 | 88 % |
| es_sin_cambios | reparada (adds words) | que |  | 0/0 | 1/1 | 1185 | 96 % |
| es_corto | ✓ |  |  | 0/0 | 1/1 | 461 | 100 % |
| es_cita_correccion | ✓ |  |  | 0/0 | 1/1 | 720 | 98 % |
| es_pasos | ✓ | primero segundo tercero |  | 3/3 | 2/1 | 1084 | 87 % |
| es_email | ✓ |  |  | 1/0 | 5/3 | 1268 | 99 % |
| es_cambio_tema | ✓ |  |  | 0/0 | 2/2 | 1181 | 100 % |
| es_repeticion | ✓ | coma |  | 0/0 | 1/1 | 695 | 93 % |
| es_palabrota_enfasis | ✓ |  | hostia | 0/0 | 1/1 | 637 | 85 % |
| es_palabrota_cita | ✓ |  |  | 0/0 | 1/1 | 934 | 95 % |
| ca_muletillas | reparada (a word is not in the dictation) |  | doncs saps | 0/0 | 1/1 | 977 | 88 % |
| ca_correccio | reparada (a word is not in the dictation) |  | sis no millor a les | 0/0 | 1/1 | 799 | 56 % |
| ca_llista | ✓ |  |  | 4/4 | 1/1 | 859 | 100 % |
| en_fillers | reparada (a word is not in the dictation) | i want to you | so | 0/0 | 1/1 | 1014 | 89 % |
| en_list | ✓ | three things |  | 3/3 | 1/1 | 792 | 83 % |
| en_correction | ✓ |  |  | 0/0 | 1/1 | 601 | 100 % |
| mezcla_commit | ✓ |  |  | 0/0 | 1/1 | 795 | 96 % |
| es_numeros | ✓ |  |  | 0/0 | 1/1 | 829 | 100 % |
| es_pregunta | ✓ |  |  | 0/0 | 1/1 | 653 | 100 % |
| es_ideas_parrafos | ✓ | la cosa es que se luego |  | 0/0 | 2/2 | 1278 | 91 % |
| es_tareas | ✓ |  |  | 3/4 | 1/1 | 834 | 96 % |
| es_dos_cosas | ✓ |  |  | 0/0 | 1/1 | 503 | 100 % |
| es_lista_y_frase | reparada (adds words) |  | y | 0/3 | 2/2 | 764 | 89 % |
| es_arranque | reparada (a word is not in the dictation) |  | eh bueno nada que | 0/0 | 1/1 | 671 | 69 % |
| es_correccion_cifra | reparada (a word is not in the dictation) |  |  | 0/0 | 4/1 | 784 | 84 % |
| es_tecnico | ✓ |  |  | 0/0 | 1/1 | 757 | 100 % |
| ca_es_mezcla | ✓ |  | doncs | 0/0 | 1/1 | 775 | 90 % |
| es_limpio_email | reparada (adds words) |  |  | 0/0 | 2/1 | 921 | 98 % |
