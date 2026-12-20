import '../models/notificacion.dart';
import '../models/usuario.dart';
import 'menu_mensual_pdf.dart';
import 'notificacion_repository.dart';
import 'usuario_repository.dart';

/// Avisa a las familias de que ya está el menú del comedor de un mes, para
/// que lo vean o lo descarguen desde su panel.
class AvisoMenuFamilias {
  AvisoMenuFamilias({
    UsuarioRepository? usuarios,
    NotificacionRepository? notificaciones,
  }) : _usuarios = usuarios ?? UsuarioRepository(),
       _notificaciones = notificaciones ?? NotificacionRepository();

  final UsuarioRepository _usuarios;
  final NotificacionRepository _notificaciones;

  /// Envía el aviso del menú de [mes] a todas las familias activas.
  /// Devuelve a cuántas ha avisado.
  Future<int> enviar({required DateTime mes, required Usuario emisor}) async {
    final usuarios = await _usuarios.listarUsuarios();
    final familiares = usuarios
        .where(
          (u) =>
              u.rol == RolUsuario.familiar &&
              u.estado == EstadoCuenta.activa &&
              u.alumnoIds.isNotEmpty,
        )
        .map((u) => u.id)
        .toList();
    if (familiares.isEmpty) return 0;
    final nombreMes = MenuMensualPdf.nombreMes(mes);
    final ahora = DateTime.now();
    await _notificaciones.guardarNotificacionEnBD(
      Notificacion(
        idNotificacion: '',
        idTarea: '',
        idAlumnos: const [],
        idFamiliares: familiares,
        fecha: ahora,
        hora: ahora,
        titulo: 'Menú del comedor de $nombreMes',
        mensaje:
            'Ya está el menú del comedor de $nombreMes. Puedes verlo y '
            'descargarlo en "Menú".',
        emisorId: emisor.id,
        emisorNombre: emisor.nombre,
        urgente: false,
        tipo: Notificacion.tipoMenuMensual,
      ),
    );
    return familiares.length;
  }
}
