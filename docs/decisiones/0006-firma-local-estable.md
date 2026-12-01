# 0006. Certificado de firma local para que macOS no olvide los permisos

- **Fecha**: 2026-11-30
- **Estado**: Aceptada
- **Proyecto**: Dictado por voz

## Contexto

Primera prueba real de la app: el permiso de Accesibilidad estaba activado en Ajustes del Sistema y aun así el atajo no hacía nada. No salía la píldora ni había ningún error visible.

Los registros del sistema (`log show`, proceso `tccd`, que es el que gestiona los permisos) lo explicaron:

```
Failed to match existing code requirement for subject dev.dictado.mac
and service kTCCServiceAccessibility
    cdhash H"bebbd9a7…"
    cdhash H"91e83a7a…"
```

Con firma *ad hoc* (sin certificado), macOS identifica la app por el **hash de su binario** (`cdhash`). Cada recompilación genera un hash nuevo, así que para macOS es otra app. Además, `tccd` conservaba en caché la identidad de una compilación anterior y rechazaba la actual aunque el interruptor estuviera encendido. Ni reiniciar la app ni volver a activar el interruptor lo arreglaban.

Dato de contexto: en este macOS el panel ya no se llama "Accesibilidad" sino **"Control de dispositivos y acceso a datos"**, lo que también confundió en la primera prueba. La guía de instalación recoge los dos nombres.

## Opciones consideradas

1. **Seguir con la firma *ad hoc* y reactivar el permiso tras cada compilación.** No cuesta nada, pero es frágil: aquí ni siquiera bastó con reactivarlo, por la caché de `tccd`. Inviable para iterar el diseño, que exige recompilar decenas de veces.
2. **Certificado "Apple Development" con un Apple ID gratuito en Xcode.** Es la vía oficial y es gratis, pero exige iniciar sesión en Xcode con el Apple ID. El script ya lo usa si existe.
3. **Apple Developer Program (99 $/año).** Resuelve también la notarización, pero cuesta dinero y no hace falta para uso propio.
4. **Certificado autofirmado local** (`scripts/setup-signing.sh`). Se crea con `openssl` y `security`, sin cuentas ni pagos. La identidad de la app pasa a ser `identifier "dev.dictado.mac" and certificate leaf = H"…"`, que no cambia al recompilar.

## Decisión

Certificado autofirmado local, "Dictado Local Signing", creado una vez con `scripts/setup-signing.sh`. `build-app.sh` lo usa automáticamente si no hay un certificado de Apple, que sigue teniendo prioridad.

## Por qué

- **Arregla la causa, no el síntoma.** El requisito de firma pasa de un hash que cambia en cada compilación a un certificado que no cambia. Comprobado: tras recompilar, `tccd` ya no registra el error y el atajo sigue funcionando sin tocar Ajustes.
- **Coste cero y sin cuentas**, coherente con la restricción del portfolio.
- **Seguridad razonable.** El certificado vive en un llavero propio (`dictado-dev.keychain-db`) con una contraseña aleatoria guardada en el llavero de sesión. Nada entra en el repositorio. Su clave solo puede firmar código, y solo la usa `codesign`.
- **Reversible:** `scripts/setup-signing.sh --remove`.

## Consecuencias

- **Para quien descargue el DMG** no cambia nada respecto a la ADR 0005: macOS sigue avisando de que el desarrollador no está identificado, porque el certificado no es de Apple. A cambio, las actualizaciones firmadas con el mismo certificado conservan el permiso.
- **Si se cambia de Mac** o se borra el llavero, se genera un certificado nuevo y hay que conceder el permiso una vez más.
- **En CI** no existe el certificado y el script cae a la firma *ad hoc*, que basta para comprobar que compila.
- **Lección para la entrevista:** cuando "no pasa nada" sin ningún error a la vista, el registro del sistema suele tener la respuesta. Aquí fueron dos minutos de `log show` frente a horas de prueba y error.
