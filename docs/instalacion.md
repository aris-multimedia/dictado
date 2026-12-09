# Instalar Dictado en tu Mac

Requisitos: Mac con chip Apple (M1 o posterior) y macOS 14 Sonoma o posterior. Unos 1,5 GB libres (app y modelo).

*Pendiente: capturas de pantalla de cada paso.*

## 1. Descargar

Descarga `Dictado-x.y.z.dmg` desde la [página de Releases](https://github.com/aris-multimedia/dictado/releases/latest).

Opcional: comprueba que el archivo no se ha alterado comparando su huella con la del archivo `.sha256` publicado junto a él:

```bash
shasum -a 256 ~/Downloads/Dictado-*.dmg
```

## 2. Instalar

Abre el `.dmg` y arrastra **Dictado** a la carpeta **Aplicaciones**.

## 3. Abrirla la primera vez

Dictado es gratuita y no está notarizada por Apple (eso requiere una licencia de pago), así que macOS la bloquea la primera vez:

1. Abre Dictado desde Aplicaciones. Aparecerá un aviso de que no se puede verificar el desarrollador. Pulsa **Aceptar**.
2. Ve a **Ajustes del Sistema → Privacidad y seguridad**.
3. Baja hasta el mensaje *"Se ha bloqueado «Dictado»…"* y pulsa **Abrir igualmente**.
4. Confirma con tu contraseña o Touch ID.

Solo hace falta una vez.

## 4. Dar permisos

Dictado pide dos permisos:

| Permiso | Para qué |
|---|---|
| **Micrófono** | Grabar lo que dictas. El audio se procesa en tu Mac y no se guarda. |
| **Accesibilidad** | Detectar el atajo ⌥ derecho desde cualquier app y pegar el texto. |

El de micrófono aparece como una ventana: pulsa **Permitir**.

El de Accesibilidad hay que activarlo a mano: **Ajustes del Sistema → Privacidad y seguridad → Accesibilidad**, y activa **Dictado**. En las versiones recientes de macOS ese apartado se llama **Control de dispositivos y acceso a datos**. También puedes abrirlo desde el menú de Dictado (icono de onda en la barra de menús) con *Activar Accesibilidad…*. La app lo detecta sola en unos segundos, sin reiniciarla.

Dictado se abre sola cada vez que inicias sesión. Si no lo quieres, desactiva *Abrir al iniciar sesión* en su menú.

## 5. Esperar al modelo (solo la primera vez)

En la barra de menús aparece un reloj de arena. Dictado:

1. Descarga el modelo de transcripción (632 MB).
2. Lo prepara para el chip de tu Mac (unos 2 minutos).

Cuando el icono cambia a una onda, está listo. Las siguientes veces arranca en unos segundos y funciona sin internet.

## 5 bis. Limpieza con IA (opcional)

En **Ajustes ▸ Limpieza con IA ▸ Descargar (3 GB)**, Dictado descarga un segundo modelo, Qwen3.5 4B. Con él quita muletillas y correcciones sobre la marcha y pone las enumeraciones en lista.

- **Nunca añade palabras.** Si lo intenta, se pega lo que dijiste.
- **Funciona sin internet** una vez descargado.
- **Memoria:** ocupa unos 3,6 GB mientras dictas y la libera tras 2 minutos sin dictar, o al momento si la desactivas.
- **Se puede desactivar** con el interruptor de Ajustes.

## 6. Dictar

- **Mantén pulsado ⌥ derecho** (la tecla Option a la derecha del espacio), habla y suelta.
- Para dictados largos: **⌥ derecho + Espacio**, habla con las manos libres y pulsa **⌥ derecho** para terminar.
- **Esc** descarta lo grabado.

El texto aparece donde esté el cursor y queda en el portapapeles por si quieres pegarlo en otro sitio.

## Problemas frecuentes

| Problema | Solución |
|---|---|
| El atajo no hace nada | Revisa que Dictado esté activado en *Accesibilidad* (o *Control de dispositivos y acceso a datos*). Si ya lo estaba, quítalo de la lista con el botón **−**, vuelve a abrir Dictado y actívalo de nuevo. |
| "Falta el permiso de micrófono" | *Ajustes del Sistema → Privacidad y seguridad → Micrófono* → activa Dictado. |
| Escribe, pero la píldora no aparece | Pasaba hasta la 0.2.0 después de suspender el Mac, sobre todo con monitores externos: macOS renovaba los escritorios y la píldora se quedaba en uno que no estabas viendo. Corregido en la 0.2.1 ([incidencia 0001](incidencias/0001-pildora-invisible-tras-reposo.md)). Con una versión anterior, actualiza o cierra y vuelve a abrir Dictado. |
| Apago la limpieza con IA y Dictado sigue ocupando ~2,5 GB | Pasaba en la 0.2.0 y la 0.2.1: la librería del modelo se quedaba la memoria al soltarlo. Corregido en la 0.2.2 ([incidencia 0002](incidencias/0002-memoria-del-editor-no-se-liberaba.md)). Con una versión anterior, actualiza o cierra y vuelve a abrir Dictado. |
| Choca con otra app de dictado | Si usas Wispr Flow u otra app con ⌥ como atajo, cámbialo o ciérrala. |
| ⌥ + tecla escribe símbolos raros | No debería: si pulsas otra tecla en los primeros 300 ms, Dictado entiende que es una combinación (como ⌥2 = @) y no graba. Si te pasa, avísame. |

## Desinstalar

1. Sal de Dictado desde su menú.
2. Borra `Dictado.app` de Aplicaciones.
3. Borra los datos (modelo e historial): `~/Library/Application Support/Dictado`.
