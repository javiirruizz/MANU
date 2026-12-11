# HU 47: copias de seguridad

## Qué hace

- **Copia manual**: Panel de administración → *Copias de seguridad* → *Hacer copia ahora*.
- **Copia automática cada 15 días**: cuando entra un administrador, si la última
  copia correcta tiene 15 días o más, se hace sola. Se puede desactivar desde la
  misma página (se guarda en `configuracion/copiasSeguridad`).
- **Se borran al año**: en cada entrada de un administrador se eliminan las copias
  con más de 365 días (contenido y registro).
- **Registro (log)**: cada copia, buena o fallida, queda en la lista con fecha,
  tipo, número de documentos, tamaño y huella SHA-256.
- **Sin corromper**: tras guardar, la copia se vuelve a leer y se compara su
  huella; al descargarla se comprueba otra vez.
- **Descarga**: botón de descarga en cada copia correcta (archivo `.json`).
- **Restaurar**: en la misma página, *Restaurar la última copia* (busca sola la
  copia buena más reciente) o *Restaurar desde archivo* (un `.json` descargado,
  por si no se quiere la última o se ha perdido el proyecto). Pide confirmación,
  comprueba la huella y, antes de tocar nada, guarda una copia *Antes de
  restaurar* con lo que hay ahora, para poder deshacerlo. Los documentos de la
  copia sustituyen a los actuales; los creados después se quedan. No restaura
  las cuentas de inicio de sesión (Firebase Authentication), solo los datos.

## Dónde se guarda y por qué

Las copias se guardan en Firestore, en `copiasSeguridad/{id}` (registro) y
`copiasSeguridad/{id}/partes` (el JSON troceado en partes de 300.000 caracteres,
por el límite de 1 MiB por documento).

No se usa Firebase Storage porque el bucket del proyecto (`*.firebasestorage.app`)
necesita el plan Blaze de pago, y Cloudinary no permite borrar archivos desde la
app sin exponer la clave secreta. Como la copia está en la misma base de datos,
protege frente a borrados o datos dañados por error, pero no frente a perder el
proyecto entero: para eso está la descarga, que conviene hacer de vez en cuando
y guardar en un equipo del centro.

Se copian las colecciones listadas en `CopiaSeguridadRepository.colecciones`
(los chats privados no se copian). Si se añade una colección nueva, hay que añadirla a
esa lista.

## Protección de datos

Las copias contienen datos personales de menores. Solo la administración puede
hacerlas, verlas y descargarlas. Si se borran los datos de una persona, siguen
en las copias hasta que caducan (un año); conviene indicarlo en la información
de privacidad del centro.
