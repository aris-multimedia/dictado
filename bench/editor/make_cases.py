#!/usr/bin/env python3
"""Writes cases.jsonl: the eval set for the AI editor (ADR 0013).

Each case is a raw transcription as Whisper writes it and the edit a careful
human editor would make under the editor's rules (remove fillers, corrections
and repetitions; add punctuation, paragraphs and lists; never add words).
All texts are invented. Real dictations go in private/ (not in git).
"""
import json
from pathlib import Path

C = []
def case(id, style, tags, input, expected=None):
    C.append({"id": id, "style": style, "tags": tags, "input": input,
              "expected": input if expected is None else expected})

case("es_lista_compra", "other", ["lista", "es"],
     "Me voy al supermercado porque quiero hacer un pastel, así que tengo que comprar huevos, harina, azúcar, cacao y nata.",
     "Me voy al supermercado porque quiero hacer un pastel, así que tengo que comprar:\n- huevos\n- harina\n- azúcar\n- cacao\n- nata")
case("es_correccion", "chat", ["correccion", "es"],
     "Oye, quedamos el martes, ah no, perdona, el miércoles a las cinco en la cafetería de siempre.",
     "Oye, quedamos el miércoles a las cinco en la cafetería de siempre.")
case("es_muletillas_prompt", "prompt", ["muletillas", "es"],
     "Vale, pues, o sea, lo que quiero es que revises el componente del historial, ¿vale? Y que añadas un test para comprobar que las fechas se guardan bien, ¿sabes?",
     "Lo que quiero es que revises el componente del historial y que añadas un test para comprobar que las fechas se guardan bien.")
case("es_sin_cambios", "prompt", ["sin_cambios", "es"],
     "Crea una función en Swift que lea el archivo de configuración y, si no existe, que devuelva los valores por defecto.")
case("es_corto", "chat", ["sin_cambios", "corto", "es"], "Gracias.")
case("es_cita_correccion", "prompt", ["trampa", "es"],
     "Cuando digo ah, no, perdona, eso quiero que lo quites del texto final.",
     "Cuando digo «ah, no, perdona», eso quiero que lo quites del texto final.")
case("es_pasos", "prompt", ["lista", "pasos", "es"],
     "Para la semana que viene propongo tres cosas. Primero, transcribir mientras se habla. Segundo, separar el texto en párrafos usando las pausas. Y tercero, preparar una batería de pruebas con dictados reales.",
     "Para la semana que viene propongo tres cosas:\n- Primero, transcribir mientras se habla.\n- Segundo, separar el texto en párrafos usando las pausas.\n- Tercero, preparar una batería de pruebas con dictados reales.")
case("es_email", "email", ["email", "muletillas", "es"],
     "Hola, Marta, buenos días. Te escribo para confirmar la reunión del jueves a las diez. Eh, si puedes, trae el presupuesto actualizado, que el cliente seguro que pregunta por los plazos. Un abrazo, Pablo.",
     "Hola, Marta, buenos días.\n\nTe escribo para confirmar la reunión del jueves a las diez. Si puedes, trae el presupuesto actualizado, que el cliente seguro que pregunta por los plazos.\n\nUn abrazo,\nPablo.")
case("es_cambio_tema", "other", ["parrafos", "es"],
     "Lo primero es que la web ya está publicada y funciona bien en el móvil. Las capturas se ven nítidas y el vídeo carga rápido. Por otro lado, el viernes tengo dentista a las nueve, así que llegaré un poco más tarde a la oficina.",
     "Lo primero es que la web ya está publicada y funciona bien en el móvil. Las capturas se ven nítidas y el vídeo carga rápido.\n\nPor otro lado, el viernes tengo dentista a las nueve, así que llegaré un poco más tarde a la oficina.")
case("es_repeticion", "prompt", ["repeticion", "es"],
     "Quiero que, que la ventana se abra, se abra en la sección de ajustes cuando pulso comando coma.",
     "Quiero que la ventana se abra en la sección de ajustes cuando pulso comando coma.")
case("es_palabrota_enfasis", "chat", ["palabrota", "es"],
     "Hostia, qué rápido va esto, de verdad que me ha sorprendido.",
     "Qué rápido va esto, de verdad que me ha sorprendido.")
case("es_palabrota_cita", "chat", ["trampa", "palabrota", "es"],
     "Y entonces el cliente me dijo, literalmente, que el informe era una mierda y que lo rehiciéramos.")
case("ca_muletillas", "chat", ["muletillas", "ca"],
     "Bon dia, doncs, eh, us escric per confirmar que dijous farem la presentació a la universitat, saps? Porteu l'ordinador carregat.",
     "Bon dia, us escric per confirmar que dijous farem la presentació a la universitat. Porteu l'ordinador carregat.")
case("ca_correccio", "chat", ["correccion", "ca"],
     "Ens veiem a les sis, no, millor a les set, a la plaça.",
     "Ens veiem a les set, a la plaça.")
case("ca_llista", "other", ["lista", "ca"],
     "Per al sopar necessitem tomàquets, ceba, all i oli d'oliva.",
     "Per al sopar necessitem:\n- tomàquets\n- ceba\n- all\n- oli d'oliva")
case("en_fillers", "prompt", ["muletillas", "en"],
     "So, um, basically, I want you to refactor the audio recorder, you know, so that it converts the input to 16 kHz mono before sending it to the model.",
     "I want you to refactor the audio recorder so that it converts the input to 16 kHz mono before sending it to the model.")
case("en_list", "prompt", ["lista", "en"],
     "The release needs three things: updated docs, a changelog and a signed build.",
     "The release needs three things:\n- updated docs\n- a changelog\n- a signed build")
case("en_correction", "chat", ["correccion", "en"],
     "Let's meet on Monday, sorry, I mean Tuesday, at the usual place.",
     "Let's meet on Tuesday, at the usual place.")
case("mezcla_commit", "prompt", ["muletillas", "mezcla"],
     "Haz un commit con el mensaje fix hotkey state machine y, eh, luego haz push a la rama main, ¿vale?",
     "Haz un commit con el mensaje «fix hotkey state machine» y luego haz push a la rama main.")
case("es_numeros", "other", ["sin_cambios", "es"],
     "Lo único que costaría dinero es notarizar la aplicación con Apple, que son 99 dólares al año, y por ahora no compensa.")
case("es_pregunta", "chat", ["muletillas", "es"],
     "¿Has visto el correo de Laura? O sea, el que mandó ayer sobre los plazos.",
     "¿Has visto el correo de Laura? El que mandó ayer sobre los plazos.")
case("es_ideas_parrafos", "prompt", ["parrafos", "muletillas", "es"],
     "Claro, la cosa es que necesitamos un modelo que no se invente frases, ¿vale? Que lo único que haga sea entender el contexto y quitar las muletillas. Luego, otra cosa que me parecería interesante es guardar palabras clave, porque hay nombres propios que el audio no pilla. Pero eso lo dejamos para después.",
     "Claro, la cosa es que necesitamos un modelo que no se invente frases. Que lo único que haga sea entender el contexto y quitar las muletillas.\n\nLuego, otra cosa que me parecería interesante es guardar palabras clave, porque hay nombres propios que el audio no pilla. Pero eso lo dejamos para después.")
case("es_tareas", "prompt", ["lista", "es"],
     "Mañana tengo que llamar al taller, mandar las fotos del presupuesto, revisar el viaje y contestar a Pablo.",
     "Mañana tengo que:\n- llamar al taller\n- mandar las fotos del presupuesto\n- revisar el viaje\n- contestar a Pablo")
case("es_dos_cosas", "chat", ["trampa", "sin_cambios", "es"],
     "Compra pan y leche cuando vuelvas.")
case("es_lista_y_frase", "chat", ["lista", "parrafos", "es"],
     "Compra huevos, harina y leche. Luego te llamo para lo del sábado.",
     "Compra:\n- huevos\n- harina\n- leche\n\nLuego te llamo para lo del sábado.")
case("es_arranque", "other", ["muletillas", "es"],
     "Eh... bueno, nada, que ya he terminado la primera versión del informe.",
     "Ya he terminado la primera versión del informe.")
case("es_correccion_cifra", "email", ["correccion", "es"],
     "El presupuesto total es de 3.000, perdón, 3.500 euros, IVA incluido.",
     "El presupuesto total es de 3.500 euros, IVA incluido.")
case("es_tecnico", "prompt", ["muletillas", "es"],
     "Añade un endpoint en la API que devuelva el health check, o sea, un simple OK con el status 200.",
     "Añade un endpoint en la API que devuelva el health check: un simple OK con el status 200.")
case("ca_es_mezcla", "chat", ["muletillas", "mezcla"],
     "Molt bé, doncs ho deixem així. Y mañana, eh, te paso el enlace del documento.",
     "Molt bé, ho deixem així. Y mañana te paso el enlace del documento.")
case("es_limpio_email", "email", ["sin_cambios", "es"],
     "Te confirmo que el envío salió ayer por la tarde. El número de seguimiento es el que te mandé por mensaje y debería llegar el lunes.")

out = Path(__file__).with_name("cases.jsonl")
out.write_text("".join(json.dumps(c, ensure_ascii=False) + "\n" for c in C))
print(f"{len(C)} cases → {out}")
