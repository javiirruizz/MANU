# Pautas para la HU 44: gestión de permisos de privacidad (familiar)

La HU 46 (supervisión de consentimientos por la administración) ya está hecha,
así que el modelo de datos y el repositorio **ya existen**. Para la HU 44 solo
hace falta la pantalla del familiar. No crees otra colección ni otro modelo:
usa estos, así lo que marque la familia lo ve al momento la administración.

## Qué hay ya hecho

| Pieza | Archivo | Para qué |
|---|---|---|
| `TipoConsentimiento` | `lib/models/tipo_consentimiento.dart` | Los 4 permisos: `redSocial`, `subirImagenes`, `etiquetado`, `visibilidadDatos` (cada uno con `nombre` y `descripcion` para la pantalla) |
| `ConsentimientosAlumno` | `lib/models/consentimientos_alumno.dart` | Los permisos de un alumno. `concedido(tipo)` dice si está dado |
| `ConsentimientoRepository` | `lib/data/consentimiento_repository.dart` | Leer y cambiar los permisos; guarda el historial |

En Firestore se guarda en `consentimientos/{alumnoId}` y cada cambio se apunta
en `historialConsentimientos` (lo hace el repositorio, no hay que hacer nada).

## Lo que tiene que hacer la pantalla del familiar

1. Para cada hijo o hija del familiar (`familiar.alumnoIds`), escuchar sus permisos:
   ```dart
   final repo = ConsentimientoRepository();
   repo.streamDe(alumnoId) // Stream<ConsentimientosAlumno>
   ```
2. Pintar **una casilla explícita por permiso** (`CheckboxListTile` o `SwitchListTile`)
   recorriendo `TipoConsentimiento.values`, con `tipo.nombre` como título y
   `tipo.descripcion` como subtítulo. Marcada si `consentimientos.concedido(tipo)`.
3. Al cambiar una casilla:
   ```dart
   await repo.cambiarPorFamilia(familiar: usuario, alumnoId: alumnoId, tipo: tipo, conceder: valor);
   ```
   - Lanza `AccesoDenegadoException` si el familiar no está vinculado a ese alumno: enseña el mensaje.
   - No hace falta refrescar nada: el `Stream` trae el cambio solo.
4. Poner el acceso en el panel del familiar (`lib/views/familiar/familiar_home_page.dart`)
   como una tarjeta más, por ejemplo "Privacidad de {nombre}".

## Reglas que ya cumple el repositorio (no las repitas)

- **Lo que no está marcado cuenta como no concedido** (consentimiento explícito, RGPD).
- Solo la familia vinculada puede **dar** un permiso. La administración solo puede **quitarlo** (HU 46).
- Si se quita `redSocial`, el alumno sale de **Mi tiempo libre** al momento (su acceso pasa a bloqueado).
- Los **exalumnos** no necesitan consentimientos: no los enseñes en esta pantalla
  (`usuario.necesitaConsentimientoFamiliar` es `false` para ellos).

## Reglas de Firestore

Las reglas ya permiten todo lo de la HU 44 (archivo `firestore.rules` del proyecto,
publicado en la consola de Firebase). Para que no las rechace Firestore:

- Usa siempre `cambiarPorFamilia`, no escribas en `consentimientos` a mano: las reglas
  solo aceptan los campos `alumnoId`, `permisos`, `actualizadoPor` (el uid del familiar)
  y `actualizadoEn`.
- El familiar solo puede escribir en los consentimientos de los alumnos que tiene en su
  `alumnoIds`. Si sale `permission-denied`, revisa que el alumno esté vinculado a ese familiar.
- Si cambias o añades reglas, parte de `firestore.rules` y pásale el archivo entero a
  quien publique, para no borrar las de las otras HU.

## Qué tienen que comprobar las otras HU

- **HU 41 (galería) y etiquetado**: antes de subir o etiquetar, mirar
  `concedido(TipoConsentimiento.subirImagenes)` y `concedido(TipoConsentimiento.etiquetado)`.
- **HU 37.2 / 38 (invitaciones)**: solo se puede invitar a quien tenga
  `usuario.puedeUsarTiempoLibre` (y, si es alumno, `redSocial` concedido).

## Pruebas de aceptación de la HU 44 y cómo comprobarlas

- *Desactivar "Etiquetado" y comprobar que nadie puede etiquetarle*: tras `cambiarPorFamilia(..., tipo: etiquetado, conceder: false)`,
  `obtener(alumnoId)` devuelve `concedido(etiquetado) == false`.
- *Revocar la red social y comprobar que ya no recibe invitaciones*: tras quitar `redSocial`,
  el usuario tiene `accesoTiempoLibre == EstadoAccesoTiempoLibre.denegado`.

En `test/hu46_consentimientos_test.dart` hay ejemplos de cómo probar el repositorio sin Firebase.
