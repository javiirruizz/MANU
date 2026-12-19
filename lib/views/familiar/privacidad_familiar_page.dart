import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../../core/tamanos.dart';

import '../../core/app_theme.dart';
import '../../data/consentimiento_repository.dart';
import '../../data/usuario_repository.dart';
import '../../models/consentimientos_alumno.dart';
import '../../models/tipo_consentimiento.dart';
import '../../models/usuario.dart';
import '../../viewmodels/auth_view_model.dart';
import '../widgets/avatar_usuario.dart';

/// HU 44 - Gestión de permisos de privacidad desde el perfil familiar.
/// Permite activar o desactivar mediante casillas explícitas los consentimientos
/// RGPD/LOPDGDD de cada alumno vinculado.
class PrivacidadFamiliarPage extends StatefulWidget {
  const PrivacidadFamiliarPage({
    super.key,
    this.familiar,
    this.consentimientos,
    this.usuarios,
  });

  /// Solo para pruebas: usuario y repositorios alternativos.
  final Usuario? familiar;
  final ConsentimientoRepository? consentimientos;
  final UsuarioRepository? usuarios;

  @override
  State<PrivacidadFamiliarPage> createState() => _PrivacidadFamiliarPageState();
}

class _PrivacidadFamiliarPageState extends State<PrivacidadFamiliarPage> {
  late final UsuarioRepository _usuarioRepo =
      widget.usuarios ?? UsuarioRepository();
  late final ConsentimientoRepository _consentimientoRepo =
      widget.consentimientos ??
      ConsentimientoRepository(usuarios: _usuarioRepo);

  List<Usuario> _alumnosAsignados = [];
  String? _alumnoSeleccionadoId;
  bool _cargando = true;
  final Set<TipoConsentimiento> _guardandoTipos = {};

  Usuario get _familiar =>
      widget.familiar ?? context.read<AuthViewModel>().usuario!;

  @override
  void initState() {
    super.initState();
    _cargarAlumnos();
  }

  Future<void> _cargarAlumnos() async {
    final familiar = _familiar;
    if (familiar.alumnoIds.isEmpty) {
      if (mounted) {
        setState(() {
          _alumnosAsignados = [];
          _cargando = false;
        });
      }
      return;
    }

    final todos = await _usuarioRepo.getAlumnos(soloActivos: false);
    final asignados =
        todos.where((a) => familiar.alumnoIds.contains(a.id)).toList()
          ..sort((a, b) => a.nombre.compareTo(b.nombre));

    if (!mounted) return;
    setState(() {
      _alumnosAsignados = asignados;
      if (asignados.isNotEmpty) {
        _alumnoSeleccionadoId = asignados.first.id;
      }
      _cargando = false;
    });
  }

  Usuario? get _alumnoActual {
    if (_alumnoSeleccionadoId == null) return null;
    return _alumnosAsignados
        .where((a) => a.id == _alumnoSeleccionadoId)
        .firstOrNull;
  }

  Future<void> _alternarPermiso({
    required Usuario alumno,
    required TipoConsentimiento tipo,
    required bool conceder,
  }) async {
    if (_guardandoTipos.contains(tipo)) return;

    if (!conceder && tipo == TipoConsentimiento.redSocial) {
      final confirmado = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Desactivar red social'),
          content: Text(
            'Si desactivas "${tipo.nombre}" para ${alumno.nombre}, saldrá '
            'inmediatamente de "Mi tiempo libre" y dejará de recibir invitaciones.\n\n'
            'Si más adelante vuelves a marcar esta casilla, el centro deberá '
            'aprobar de nuevo su acceso.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Desactivar'),
            ),
          ],
        ),
      );
      if (confirmado != true || !mounted) return;
    }

    final familiar = _familiar;
    setState(() => _guardandoTipos.add(tipo));

    try {
      await _consentimientoRepo.cambiarPorFamilia(
        familiar: familiar,
        alumnoId: alumno.id,
        tipo: tipo,
        conceder: conceder,
      );

      if (!mounted) return;
      final mensaje = !conceder && tipo == TipoConsentimiento.redSocial
          ? 'Acceso a red social revocado. El alumno ya no participa en Mi tiempo libre ni recibirá invitaciones.'
          : conceder
          ? 'Permiso "${tipo.nombre}" activado.'
          : 'Permiso "${tipo.nombre}" desactivado.';

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(mensaje)));
    } on AccesoDenegadoException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.mensaje)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text('No se pudo actualizar el permiso: $e')),
        );
    } finally {
      if (mounted) {
        setState(() => _guardandoTipos.remove(tipo));
      }
    }
  }

  ({IconData icono, String detalleExtra}) _infoPermiso(
    TipoConsentimiento tipo,
  ) {
    switch (tipo) {
      case TipoConsentimiento.redSocial:
        return (
          icono: Icons.diversity_3_outlined,
          detalleExtra:
              'Si está desmarcada, se bloquea el acceso a "Mi tiempo libre" y no recibirá invitaciones de otros usuarios.',
        );
      case TipoConsentimiento.subirImagenes:
        return (
          icono: Icons.add_photo_alternate_outlined,
          detalleExtra:
              'Autoriza la subida y publicación de fotografías en las que aparezca el alumno dentro del entorno cerrado.',
        );
      case TipoConsentimiento.etiquetado:
        return (
          icono: Icons.local_offer_outlined,
          detalleExtra:
              'Si está desmarcada, ningún compañero ni usuario podrá etiquetarle en fotografías o publicaciones.',
        );
      case TipoConsentimiento.visibilidadDatos:
        return (
          icono: Icons.badge_outlined,
          detalleExtra:
              'Controla si su nombre y avatar/foto de perfil son visibles para otros participantes de la red.',
        );
    }
  }

  String _formatearFechaHora(DateTime f) {
    final d = f.day.toString().padLeft(2, '0');
    final m = f.month.toString().padLeft(2, '0');
    final h = f.hour.toString().padLeft(2, '0');
    final min = f.minute.toString().padLeft(2, '0');
    return '$d/$m/${f.year} a las $h:$min';
  }

  // ------------------------------------------------------------------ UI

  Widget _bannerLopdgdd(AppPalette p) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: p.cardTint,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.verified_user_outlined, color: p.primary, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Protección de datos y privacidad (LOPDGDD / RGPD)',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w800,
                    color: p.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Por seguridad, cualquier casilla desmarcada se considera denegada por defecto. '
                  'Los cambios se aplican al instante y quedan registrados en el historial del centro.',
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    fontWeight: FontWeight.w600,
                    color: p.textDark,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _selectorAlumno(AppPalette p) {
    final alumno = _alumnoActual!;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          AvatarUsuario(
            nombre: alumno.nombre,
            fotoUrl: alumno.fotoUrl,
            size: 46,
          ),
          const SizedBox(width: 12),
          Text(
            'Alumno:',
            style: TextStyle(
              fontSize: context.letra(Letra.detalle),
              fontWeight: FontWeight.w800,
              color: p.textDark,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _alumnosAsignados.length == 1
                ? Text(
                    alumno.nombre,
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                      color: p.primary,
                    ),
                  )
                : DropdownButton<String>(
                    value: _alumnoSeleccionadoId,
                    isExpanded: true,
                    underline: const SizedBox(),
                    style: TextStyle(
                      fontSize: context.letra(Letra.normal),
                      fontWeight: FontWeight.w800,
                      color: p.primary,
                    ),
                    items: _alumnosAsignados
                        .map(
                          (a) => DropdownMenuItem(
                            value: a.id,
                            child: Text(a.nombre),
                          ),
                        )
                        .toList(),
                    onChanged: (val) =>
                        setState(() => _alumnoSeleccionadoId = val),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _tarjetaCasillaPermiso({
    required Usuario alumno,
    required TipoConsentimiento tipo,
    required bool concedido,
    required AppPalette p,
  }) {
    final info = _infoPermiso(tipo);
    final guardando = _guardandoTipos.contains(tipo);

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: guardando
            ? null
            : () => _alternarPermiso(
                alumno: alumno,
                tipo: tipo,
                conceder: !concedido,
              ),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: concedido ? p.primary : p.divider,
              width: concedido ? 2 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: concedido ? p.greenSoft : p.background,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  info.icono,
                  color: concedido ? p.greenDark : p.textSoft,
                  size: 26,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            tipo.nombre,
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w800,
                              color: p.textDark,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: concedido ? p.greenSoft : p.orangeSoft,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            concedido ? 'Autorizado' : 'Desactivado',
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w800,
                              color: concedido ? p.greenDark : p.orange,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      tipo.descripcion,
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        fontWeight: FontWeight.w700,
                        color: p.textDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      info.detalleExtra,
                      style: TextStyle(
                        fontSize: context.letra(Letra.detalle),
                        color: p.textSoft,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 44,
                height: 44,
                child: Center(
                  child: guardando
                      ? SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: p.primary,
                          ),
                        )
                      : Transform.scale(
                          scale: 1.25,
                          child: Checkbox(
                            value: concedido,
                            activeColor: p.primary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(6),
                            ),
                            onChanged: (val) {
                              if (val == null) return;
                              _alternarPermiso(
                                alumno: alumno,
                                tipo: tipo,
                                conceder: val,
                              );
                            },
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _avisoExalumno(Usuario alumno, AppPalette p) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: p.divider),
      ),
      child: Row(
        children: [
          Icon(Icons.info_outline, color: p.primary, size: 30),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              '${alumno.nombre} tiene perfil de exalumno autónomo y gestiona '
              'directamente su propia privacidad sin requerir consentimiento familiar.',
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w600,
                color: p.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _sinAlumnos(AppPalette p) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 560),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(24),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.family_restroom, size: 64, color: p.primary),
                const SizedBox(height: 16),
                Text(
                  'No tienes ningún alumno asignado a tu cuenta.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.normal),
                    fontWeight: FontWeight.w800,
                    color: p.textDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Contacta con la administración del colegio para que vinculen tu cuenta con el estudiante.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: context.letra(Letra.detalle),
                    color: p.textSoft,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(title: Text('Privacidad y permisos', style: null)),
      body: SafeArea(
        child: _cargando
            ? Center(child: CircularProgressIndicator(color: p.primary))
            : _alumnosAsignados.isEmpty
            ? _sinAlumnos(p)
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: Builder(
                    builder: (context) {
                      final alumno = _alumnoActual!;

                      return StreamBuilder<ConsentimientosAlumno>(
                        key: ValueKey(alumno.id),
                        stream: _consentimientoRepo.streamDe(alumno.id),
                        builder: (context, snapshot) {
                          final consentimientos =
                              snapshot.data ??
                              ConsentimientosAlumno(alumnoId: alumno.id);

                          return SingleChildScrollView(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _bannerLopdgdd(p),
                                const SizedBox(height: 12),
                                _selectorAlumno(p),
                                const SizedBox(height: 16),
                                if (!alumno.necesitaConsentimientoFamiliar)
                                  _avisoExalumno(alumno, p)
                                else ...[
                                  if (snapshot.connectionState ==
                                          ConnectionState.waiting &&
                                      !snapshot.hasData)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 32,
                                      ),
                                      child: Center(
                                        child: CircularProgressIndicator(
                                          color: p.primary,
                                        ),
                                      ),
                                    )
                                  else ...[
                                    ...TipoConsentimiento.values.map(
                                      (tipo) => Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 12,
                                        ),
                                        child: _tarjetaCasillaPermiso(
                                          alumno: alumno,
                                          tipo: tipo,
                                          concedido: consentimientos.concedido(
                                            tipo,
                                          ),
                                          p: p,
                                        ),
                                      ),
                                    ),
                                    if (consentimientos.actualizadoEn != null)
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          top: 4,
                                          left: 4,
                                        ),
                                        child: Text(
                                          'Última actualización: ${_formatearFechaHora(consentimientos.actualizadoEn!)}',
                                          style: TextStyle(
                                            fontSize: context.letra(
                                              Letra.detalle,
                                            ),
                                            fontStyle: FontStyle.italic,
                                            color: p.textSoft,
                                          ),
                                        ),
                                      ),
                                  ],
                                ],
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
      ),
    );
  }
}
