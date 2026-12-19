import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'widgets/formulario_tarea.dart';
import '../core/tamanos.dart';

import '../core/app_colors.dart';
import '../data/clase_repository.dart';
import '../models/ajustes_letra.dart';
import '../models/avatar_animal.dart';
import '../models/clase.dart';
import '../models/pictograma_clave.dart';
import '../models/usuario.dart';
import '../viewmodels/usuario_view_model.dart';
import 'widgets/avatar_usuario.dart';
import 'widgets/pictograma_password_pad.dart';

class AltaUsuarioPage extends StatefulWidget {
  const AltaUsuarioPage({super.key});

  @override
  State<AltaUsuarioPage> createState() => _AltaUsuarioPageState();
}

class _AltaUsuarioPageState extends State<AltaUsuarioPage> {
  final _busquedaCtrl = TextEditingController();
  final _nombreCtrl = TextEditingController();
  final _usuarioCtrl = TextEditingController();
  final _dniCtrl = TextEditingController();
  final _telefonoCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  RolUsuario _rol = RolUsuario.alumno;
  DateTime? _fechaNacimiento;
  final Set<String> _alumnosSeleccionadosIds = {};
  String? _claseSeleccionadaId;
  String? _fotoUrl;
  ModoLogin _modoLogin = ModoLogin.texto;
  List<PictogramaClave> _secuenciaInicial = const [];
  bool _pedirCambioPrimerAcceso = true;
  bool _soloPictogramas = false;
  String? _errorLocal;

  late final StreamSubscription<List<Clase>> _clasesSub;
  List<Clase> _clases = [];

  @override
  void initState() {
    super.initState();
    _clasesSub = ClaseRepository().getClasesStream().listen((clases) {
      if (mounted) setState(() => _clases = clases);
    });
  }

  @override
  void dispose() {
    _clasesSub.cancel();
    _busquedaCtrl.dispose();
    _nombreCtrl.dispose();
    _usuarioCtrl.dispose();
    _dniCtrl.dispose();
    _telefonoCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final ahora = DateTime.now();
    final f = await elegirFecha(
      context,
      inicial: _fechaNacimiento ?? DateTime(ahora.year - 12),
      primera: DateTime(1920),
      ultima: ahora,
    );
    if (f != null) setState(() => _fechaNacimiento = f);
  }

  Future<void> _crear() async {
    if (_nombreCtrl.text.trim().isEmpty || _usuarioCtrl.text.trim().isEmpty) {
      setState(
        () => _errorLocal = 'Nombre y nombre de usuario son obligatorios.',
      );
      return;
    }

    final vm = context.read<UsuarioViewModel>();
    if (_rol == RolUsuario.familiar &&
        vm.alumnos.isNotEmpty &&
        _alumnosSeleccionadosIds.isEmpty) {
      setState(
        () => _errorLocal =
            'Selecciona al menos un alumno para vincular al familiar.',
      );
      return;
    }

    if (_modoLogin == ModoLogin.pictogramas &&
        _secuenciaInicial.length < PictogramaClave.longitudSecuencia) {
      setState(
        () => _errorLocal =
            'Selecciona ${PictogramaClave.longitudSecuencia} pictogramas iniciales para esta cuenta.',
      );
      return;
    }

    setState(() => _errorLocal = null);

    final secuenciaUsada = List<PictogramaClave>.of(_secuenciaInicial);
    final usaPictos = _modoLogin == ModoLogin.pictogramas;
    final pediraCambio = usaPictos ? _pedirCambioPrimerAcceso : true;

    final creado = await vm.crearUsuario(
      nombre: _nombreCtrl.text,
      nombreUsuario: _usuarioCtrl.text,
      rol: _rol,
      dni: _dniCtrl.text,
      telefonoContacto: _telefonoCtrl.text,
      email: _emailCtrl.text,
      fechaNacimiento: _fechaNacimiento,
      claseId: _rol == RolUsuario.alumno ? _claseSeleccionadaId : null,
      alumnoIds: _alumnosSeleccionadosIds.toList(),
      modoLogin: _modoLogin,
      passwordInicial: usaPictos
          ? PictogramaClave.secuenciaAPassword(secuenciaUsada)
          : null,
      debeCambiarPassword: pediraCambio,
      fotoUrl: Usuario.esRolConAgenda(_rol) ? _fotoUrl : null,
      ajustesLetra: Usuario.esRolConAgenda(_rol)
          ? AjustesLetra(soloPictogramas: _soloPictogramas)
          : const AjustesLetra(),
    );

    if (creado == null || !mounted) return;

    final textoSecuencia = secuenciaUsada
        .asMap()
        .entries
        .map((e) => '${e.key + 1}.${e.value.nombre}')
        .join('  →  ');

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        title: const Text('Cuenta creada'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Entrega estos datos a la persona o a su familia.'),
            const SizedBox(height: 12),
            const Text('Nombre de usuario:'),
            SelectableText(
              creado.usuario.nombreUsuario,
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              usaPictos
                  ? (pediraCambio
                        ? 'Secuencia temporal de pictogramas:'
                        : 'Secuencia de 4 pictogramas:')
                  : 'Contraseña temporal:',
            ),
            SelectableText(
              usaPictos ? textoSecuencia : creado.passwordTemporal,
              style: TextStyle(
                fontSize: context.letra(Letra.detalle),
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              usaPictos
                  ? (pediraCambio
                        ? 'En su primer acceso el alumno elegirá sus propios 4 pictogramas.'
                        : 'El alumno ya puede entrar directamente pulsando estos 4 pictogramas.')
                  : 'Solo se muestra una vez. En su primer acceso tendrá que cambiarla.',
              style: const TextStyle(color: AppColors.textSoft),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Clipboard.setData(
              ClipboardData(
                text: usaPictos
                    ? 'Usuario: ${creado.usuario.nombreUsuario}\n'
                          'Pictogramas: $textoSecuencia'
                    : 'Usuario: ${creado.usuario.nombreUsuario}\n'
                          'Contraseña: ${creado.passwordTemporal}',
              ),
            ),
            child: const Text('Copiar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Hecho'),
          ),
        ],
      ),
    );

    _nombreCtrl.clear();
    _usuarioCtrl.clear();
    _dniCtrl.clear();
    _telefonoCtrl.clear();
    _emailCtrl.clear();
    setState(() {
      _rol = RolUsuario.alumno;
      _fechaNacimiento = null;
      _claseSeleccionadaId = null;
      _fotoUrl = null;
      _alumnosSeleccionadosIds.clear();
      _modoLogin = ModoLogin.texto;
      _secuenciaInicial = const [];
      _pedirCambioPrimerAcceso = true;
      _soloPictogramas = false;
    });
  }

  Future<void> _editarUsuario(Usuario u) async {
    final vm = context.read<UsuarioViewModel>();
    final guardado = await showDialog<bool>(
      context: context,
      builder: (_) => _EditarUsuarioDialog(
        usuario: u,
        alumnos: vm.alumnos,
        clases: _clases,
        vm: vm,
      ),
    );

    if (guardado == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(vm.mensajeExito ?? 'Datos del usuario actualizados.'),
        ),
      );
    }
  }

  Future<void> _asignarClase(Usuario u) async {
    String? claseElegidaId = u.claseId;
    final guardar = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Row(
            children: [
              const Icon(Icons.school_outlined, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Asignar clase a ${u.nombre}',
                  style: TextStyle(fontSize: context.letra(Letra.detalle)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Selecciona la clase o aula a la que pertenece este alumno:',
                style: TextStyle(
                  fontSize: context.letra(Letra.detalle),
                  color: AppColors.textSoft,
                ),
              ),
              const SizedBox(height: 16),
              if (_clases.isEmpty)
                Text(
                  'No hay clases creadas. Puedes crear clases desde el panel de administración.',
                  style: TextStyle(
                    color: AppColors.orange,
                    fontSize: context.letra(Letra.detalle),
                  ),
                )
              else
                DropdownButtonFormField<String?>(
                  value: _clases.any((c) => c.id == claseElegidaId)
                      ? claseElegidaId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Clase',
                    prefixIcon: Icon(Icons.meeting_room_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('(Sin clase asignada)'),
                    ),
                    ..._clases.map(
                      (c) =>
                          DropdownMenuItem(value: c.id, child: Text(c.nombre)),
                    ),
                  ],
                  onChanged: (val) =>
                      setDialogState(() => claseElegidaId = val),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );

    if (guardar == true && mounted) {
      final vm = context.read<UsuarioViewModel>();
      final ok = await vm.asignarClase(alumnoId: u.id, claseId: claseElegidaId);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? (vm.mensajeExito ?? 'Clase asignada correctamente.')
                : (vm.mensajeError ?? 'No se pudo asignar la clase.'),
          ),
        ),
      );
    }
  }

  Future<void> _restablecerPassword(Usuario u) async {
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Restablecer contraseña'),
        content: Text(
          'Se enviará un correo a ${u.email} con un enlace de un solo uso '
          'para que ${u.nombre} elija una contraseña nueva.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: const Text('Enviar correo'),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    final vm = context.read<UsuarioViewModel>();
    final correo = await vm.restablecerPassword(u.id);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          correo != null
              ? 'Correo enviado a $correo. Revisa también la carpeta de spam.'
              : (vm.mensajeError ?? 'Error al restablecer contraseña.'),
        ),
      ),
    );
  }

  Future<void> _cambiarEstado(Usuario u, EstadoCuenta nuevo) async {
    final (titulo, texto, boton) = switch (nuevo) {
      EstadoCuenta.suspendida => (
        'Suspender cuenta',
        '${u.nombre} no podrá iniciar sesión hasta que reactives su cuenta. '
            'Sus datos se conservan.',
        'Suspender',
      ),
      EstadoCuenta.baja => (
        'Dar de baja',
        '${u.nombre} perderá el acceso definitivamente. Su historial quedará '
            'archivado y no se eliminará de los registros del colegio.',
        'Dar de baja',
      ),
      EstadoCuenta.activa => (
        'Reactivar cuenta',
        '${u.nombre} podrá volver a iniciar sesión.',
        'Reactivar',
      ),
    };

    final confirmar = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(titulo),
        content: Text(texto),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: nuevo == EstadoCuenta.baja
                ? FilledButton.styleFrom(backgroundColor: Colors.red)
                : null,
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(boton),
          ),
        ],
      ),
    );

    if (confirmar != true || !mounted) return;

    final vm = context.read<UsuarioViewModel>();
    final ok = await vm.cambiarEstado(u.id, nuevo);
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (vm.mensajeExito ?? 'Estado actualizado.')
              : (vm.mensajeError ?? 'No se pudo cambiar el estado.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<UsuarioViewModel>();

    if (!vm.solicitante.tienePermiso(PermisoUsuario.gestionarUsuarios)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gestión de usuarios')),
        body: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Acceso denegado: no tienes permiso para gestionar usuarios.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.letra(Letra.detalle)),
            ),
          ),
        ),
      );
    }

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Gestión de usuarios'),
          bottom: const TabBar(
            tabs: [
              Tab(
                icon: Icon(Icons.people_outline),
                text: 'Usuarios registrados',
              ),
              Tab(icon: Icon(Icons.person_add_outlined), text: 'Dar de alta'),
            ],
          ),
        ),
        body: TabBarView(children: [_buildTabUsuarios(vm), _buildTabAlta(vm)]),
      ),
    );
  }

  Widget _buildTabUsuarios(UsuarioViewModel vm) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _busquedaCtrl,
                onChanged: vm.filtrarPorTexto,
                decoration: InputDecoration(
                  hintText: 'Buscar por nombre, usuario o DNI...',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: vm.filtroTexto.isNotEmpty
                      ? IconButton(
                          tooltip: 'Limpiar búsqueda',
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _busquedaCtrl.clear();
                            vm.filtrarPorTexto('');
                          },
                        )
                      : null,
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ChoiceChip(
                      label: const Text('Todos'),
                      selected: vm.filtroRol == null,
                      onSelected: (_) => vm.filtrarPorRol(null),
                    ),
                    const SizedBox(width: 8),
                    for (final r in RolUsuario.values) ...[
                      ChoiceChip(
                        label: Text(_nombreRol(r)),
                        selected: vm.filtroRol == r,
                        onSelected: (_) =>
                            vm.filtrarPorRol(vm.filtroRol == r ? null : r),
                      ),
                      const SizedBox(width: 8),
                    ],
                    FilterChip(
                      avatar: const Icon(Icons.archive_outlined, size: 18),
                      label: const Text('Bajas'),
                      selected: vm.verBajas,
                      onSelected: (_) => vm.alternarBajas(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: vm.cargando && vm.usuarios.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : vm.usuarios.isEmpty
                    ? const Center(
                        child: Text(
                          'No se encontraron usuarios con ese criterio.',
                          style: TextStyle(color: AppColors.textSoft),
                        ),
                      )
                    : ListView.separated(
                        itemCount: vm.usuarios.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, index) {
                          final u = vm.usuarios[index];
                          final clase =
                              u.rol == RolUsuario.alumno && u.claseId != null
                              ? _clases
                                    .where((c) => c.id == u.claseId)
                                    .firstOrNull
                              : null;

                          return ListTile(
                            leading: AvatarUsuario(
                              nombre: u.nombre,
                              fotoUrl: u.fotoUrl,
                              size: 44,
                            ),
                            title: Text(
                              u.nombre,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            subtitle: Text(
                              '${u.nombreUsuario} ·${_nombreRol(u.rol)}'
                              '${u.usaLoginPictogramas ? ' · Pictogramas' : ''}'
                              '${u.rol == RolUsuario.alumno ? (clase != null ? ' · Clase: ${clase.nombre}' : ' · Sin clase') : ''}'
                              '${u.dni != null ? ' · DNI: ${u.dni}' : ''}'
                              '${u.estado == EstadoCuenta.suspendida ? ' · SUSPENDIDA' : ''}'
                              '${u.estado == EstadoCuenta.baja ? ' · BAJA' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (u.rol == RolUsuario.alumno &&
                                    u.estado != EstadoCuenta.baja)
                                  IconButton(
                                    tooltip: 'Asignar / Cambiar clase',
                                    icon: const Icon(Icons.school_outlined),
                                    onPressed: vm.cargando
                                        ? null
                                        : () => _asignarClase(u),
                                  ),
                                IconButton(
                                  tooltip: 'Editar usuario',
                                  icon: const Icon(Icons.edit_outlined),
                                  onPressed: vm.cargando
                                      ? null
                                      : () => _editarUsuario(u),
                                ),
                                IconButton(
                                  tooltip: (u.email == null || u.email!.isEmpty)
                                      ? 'Sin correo de recuperación'
                                      : 'Restablecer contraseña por correo',
                                  icon: const Icon(Icons.lock_reset),
                                  onPressed:
                                      (vm.cargando ||
                                          u.email == null ||
                                          u.email!.isEmpty)
                                      ? null
                                      : () => _restablecerPassword(u),
                                ),
                                if (u.estado != EstadoCuenta.baja)
                                  PopupMenuButton<EstadoCuenta>(
                                    tooltip: 'Estado de la cuenta',
                                    icon: const Icon(
                                      Icons.manage_accounts_outlined,
                                    ),
                                    enabled: !vm.cargando,
                                    onSelected: (e) => _cambiarEstado(u, e),
                                    itemBuilder: (_) => [
                                      if (u.estado == EstadoCuenta.activa)
                                        const PopupMenuItem(
                                          value: EstadoCuenta.suspendida,
                                          child: Text('Suspender'),
                                        )
                                      else
                                        const PopupMenuItem(
                                          value: EstadoCuenta.activa,
                                          child: Text('Reactivar'),
                                        ),
                                      const PopupMenuItem(
                                        value: EstadoCuenta.baja,
                                        child: Text('Dar de baja'),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabAlta(UsuarioViewModel vm) {
    final error = _errorLocal ?? vm.mensajeError;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Card(
            color: AppColors.surface,
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nombreCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nombre completo *',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _usuarioCtrl,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Nombre de usuario * (ej. lucas.gomez)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<RolUsuario>(
                    initialValue: _rol,
                    decoration: const InputDecoration(
                      labelText: 'Perfil *',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final r in RolUsuario.values)
                        DropdownMenuItem(value: r, child: Text(_nombreRol(r))),
                    ],
                    onChanged: (r) => setState(() {
                      _rol = r ?? _rol;
                      if (_rol != RolUsuario.familiar) {
                        _alumnosSeleccionadosIds.clear();
                      }
                      if (_rol != RolUsuario.alumno) {
                        _claseSeleccionadaId = null;
                      }
                      if (!Usuario.esRolConAgenda(_rol)) {
                        _fotoUrl = null;
                        _soloPictogramas = false;
                      }
                    }),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<ModoLogin>(
                    value: _modoLogin,
                    decoration: const InputDecoration(
                      labelText: 'Modo de inicio de sesión (preferencia)',
                      prefixIcon: Icon(Icons.login_outlined),
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final m in ModoLogin.values)
                        DropdownMenuItem(value: m, child: Text(m.etiqueta)),
                    ],
                    onChanged: (m) => setState(() {
                      _modoLogin = m ?? ModoLogin.texto;
                      if (_modoLogin == ModoLogin.pictogramas) {
                        if (_secuenciaInicial.isEmpty) {
                          _secuenciaInicial =
                              PictogramaClave.generarSecuenciaAleatoria();
                        }
                        if (Usuario.esRolConAgenda(_rol)) {
                          _soloPictogramas = true;
                        }
                      }
                    }),
                  ),
                  if (Usuario.esRolConAgenda(_rol))
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _soloPictogramas,
                      onChanged: (v) => setState(() {
                        _soloPictogramas = v;
                        if (v) {
                          _modoLogin = ModoLogin.pictogramas;
                          if (_secuenciaInicial.isEmpty) {
                            _secuenciaInicial =
                                PictogramaClave.generarSecuenciaAleatoria();
                          }
                        }
                      }),
                      title: const Text('Agenda solo con pictogramas'),
                      subtitle: Text(
                        'Activa el modo visual sin texto y la entrada con 4 pictogramas.',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                        ),
                      ),
                    ),
                  if (_modoLogin == ModoLogin.pictogramas) ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Secuencia temporal inicial:',
                            style: TextStyle(
                              fontSize: context.letra(Letra.detalle),
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => setState(() {
                            _secuenciaInicial =
                                PictogramaClave.generarSecuenciaAleatoria();
                          }),
                          icon: const Icon(Icons.refresh, size: 18),
                          label: const Text('Generar otra'),
                        ),
                      ],
                    ),
                    PictogramaPasswordPad(
                      compacto: true,
                      secuencia: _secuenciaInicial,
                      onChanged: (s) => setState(() => _secuenciaInicial = s),
                    ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _pedirCambioPrimerAcceso,
                      onChanged: (v) =>
                          setState(() => _pedirCambioPrimerAcceso = v ?? true),
                      title: Text(
                        'El alumno elegirá sus propios pictogramas en el primer acceso',
                        style: TextStyle(
                          fontSize: context.letra(Letra.detalle),
                        ),
                      ),
                    ),
                  ],
                  if (Usuario.esRolConAgenda(_rol)) ...[
                    const SizedBox(height: 12),
                    _SelectorAvatarInicial(
                      valorActual: _fotoUrl,
                      onChanged: (v) => setState(() => _fotoUrl = v),
                    ),
                  ],
                  if (_rol == RolUsuario.alumno) ...[
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String?>(
                      value: _claseSeleccionadaId,
                      decoration: const InputDecoration(
                        labelText: 'Clase asignada (opcional)',
                        prefixIcon: Icon(Icons.school_outlined),
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Sin clase asignada'),
                        ),
                        ..._clases.map(
                          (c) => DropdownMenuItem(
                            value: c.id,
                            child: Text(c.nombre),
                          ),
                        ),
                      ],
                      onChanged: (val) =>
                          setState(() => _claseSeleccionadaId = val),
                    ),
                  ],
                  if (_rol == RolUsuario.familiar) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.cardBlue,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.primary.withAlpha(60),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Alumno(s) vinculados a este familiar *',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (vm.alumnos.isEmpty)
                            Text(
                              'No hay alumnos registrados todavía. Crea primero la cuenta del alumno.',
                              style: TextStyle(
                                fontSize: context.letra(Letra.detalle),
                                color: AppColors.textSoft,
                              ),
                            )
                          else
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              children: vm.alumnos.map((alumno) {
                                final seleccionado = _alumnosSeleccionadosIds
                                    .contains(alumno.id);
                                return FilterChip(
                                  label: Text(alumno.nombre),
                                  selected: seleccionado,
                                  onSelected: (val) {
                                    setState(() {
                                      if (val) {
                                        _alumnosSeleccionadosIds.add(alumno.id);
                                      } else {
                                        _alumnosSeleccionadosIds.remove(
                                          alumno.id,
                                        );
                                      }
                                    });
                                  },
                                );
                              }).toList(),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _dniCtrl,
                    decoration: const InputDecoration(
                      labelText: 'DNI (opcional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _telefonoCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Teléfono de contacto (opcional)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    decoration: const InputDecoration(
                      labelText: 'Correo de recuperación (opcional)',
                      helperText:
                          'Necesario para poder restablecer la contraseña por correo.',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _elegirFecha,
                    icon: const Icon(Icons.cake_outlined),
                    label: Text(
                      _fechaNacimiento == null
                          ? 'Fecha de nacimiento (opcional)'
                          : '${_fechaNacimiento!.day}/${_fechaNacimiento!.month}/${_fechaNacimiento!.year}',
                    ),
                  ),
                  if (error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      error,
                      style: const TextStyle(color: Colors.red),
                      textAlign: TextAlign.center,
                    ),
                  ],
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: vm.cargando ? null : _crear,
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: vm.cargando
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Crear cuenta'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _nombreRol(RolUsuario r) => switch (r) {
    RolUsuario.administrador => 'Administrador',
    RolUsuario.profesor => 'Profesor',
    RolUsuario.familiar => 'Familiar',
    RolUsuario.alumno => 'Alumno',
    RolUsuario.exalumno => 'Exalumno',
  };
}

class _EditarUsuarioDialog extends StatefulWidget {
  const _EditarUsuarioDialog({
    required this.usuario,
    required this.alumnos,
    this.clases = const [],
    required this.vm,
  });

  final Usuario usuario;
  final List<Usuario> alumnos;
  final List<Clase> clases;
  final UsuarioViewModel vm;

  @override
  State<_EditarUsuarioDialog> createState() => _EditarUsuarioDialogState();
}

class _EditarUsuarioDialogState extends State<_EditarUsuarioDialog> {
  late final TextEditingController _nombreCtrl;
  late final TextEditingController _dniCtrl;
  late final TextEditingController _telefonoCtrl;
  DateTime? _fechaNacimiento;
  String? _claseId;
  String? _fotoUrl;
  late final Set<String> _alumnosIds;
  String? _errorDialogo;
  bool _guardando = false;

  @override
  void initState() {
    super.initState();
    _nombreCtrl = TextEditingController(text: widget.usuario.nombre);
    _dniCtrl = TextEditingController(text: widget.usuario.dni ?? '');
    _telefonoCtrl = TextEditingController(
      text: widget.usuario.telefonoContacto ?? '',
    );
    _fechaNacimiento = widget.usuario.fechaNacimiento;
    _claseId = widget.usuario.claseId;
    _fotoUrl = widget.usuario.fotoUrl;
    _alumnosIds = Set.of(widget.usuario.alumnoIds);
  }

  @override
  void dispose() {
    _nombreCtrl.dispose();
    _dniCtrl.dispose();
    _telefonoCtrl.dispose();
    super.dispose();
  }

  Future<void> _elegirFecha() async {
    final ahora = DateTime.now();
    final f = await elegirFecha(
      context,
      inicial: _fechaNacimiento ?? DateTime(ahora.year - 12),
      primera: DateTime(1920),
      ultima: ahora,
    );
    if (f != null) setState(() => _fechaNacimiento = f);
  }

  Future<void> _guardar() async {
    if (widget.usuario.rol == RolUsuario.familiar &&
        widget.alumnos.isNotEmpty &&
        _alumnosIds.isEmpty) {
      setState(
        () => _errorDialogo =
            'Selecciona al menos un alumno para vincular al familiar.',
      );
      return;
    }

    setState(() {
      _errorDialogo = null;
      _guardando = true;
    });

    final ok = await widget.vm.modificarUsuario(
      usuarioId: widget.usuario.id,
      nombre: _nombreCtrl.text,
      nombreUsuario: widget.usuario.nombreUsuario,
      dni: _dniCtrl.text,
      telefonoContacto: _telefonoCtrl.text,
      fechaNacimiento: _fechaNacimiento,
      limpiarFechaNacimiento: _fechaNacimiento == null,
      claseId: widget.usuario.rol == RolUsuario.alumno ? _claseId : null,
      limpiarClase: widget.usuario.rol == RolUsuario.alumno && _claseId == null,
      alumnoIds: widget.usuario.rol == RolUsuario.familiar
          ? _alumnosIds.toList()
          : null,
      fotoUrl: widget.usuario.tieneAgenda ? _fotoUrl : null,
      limpiarFotoUrl:
          widget.usuario.tieneAgenda &&
          _fotoUrl == null &&
          widget.usuario.fotoUrl != null,
    );

    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _guardando = false;
        _errorDialogo = widget.vm.mensajeError;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Editar usuario'),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _nombreCtrl,
                decoration: const InputDecoration(
                  labelText: 'Nombre completo *',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextFormField(
                initialValue: widget.usuario.nombreUsuario,
                enabled: false,
                decoration: const InputDecoration(
                  labelText: 'Nombre de usuario (no editable)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _dniCtrl,
                decoration: const InputDecoration(
                  labelText: 'DNI (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _telefonoCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(
                  labelText: 'Teléfono de contacto (opcional)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _elegirFecha,
                      icon: const Icon(Icons.cake_outlined),
                      label: Text(
                        _fechaNacimiento == null
                            ? 'Fecha de nacimiento (opcional)'
                            : '${_fechaNacimiento!.day}/${_fechaNacimiento!.month}/${_fechaNacimiento!.year}',
                      ),
                    ),
                  ),
                  if (_fechaNacimiento != null)
                    IconButton(
                      tooltip: 'Quitar fecha',
                      onPressed: () => setState(() => _fechaNacimiento = null),
                      icon: const Icon(Icons.clear),
                    ),
                ],
              ),
              if (widget.usuario.tieneAgenda) ...[
                const SizedBox(height: 12),
                _SelectorAvatarInicial(
                  valorActual: _fotoUrl,
                  onChanged: (v) => setState(() => _fotoUrl = v),
                ),
              ],
              if (widget.usuario.rol == RolUsuario.alumno) ...[
                const SizedBox(height: 12),
                DropdownButtonFormField<String?>(
                  value: widget.clases.any((c) => c.id == _claseId)
                      ? _claseId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Clase asignada',
                    prefixIcon: Icon(Icons.school_outlined),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    const DropdownMenuItem(
                      value: null,
                      child: Text('(Sin clase asignada)'),
                    ),
                    ...widget.clases.map(
                      (c) =>
                          DropdownMenuItem(value: c.id, child: Text(c.nombre)),
                    ),
                  ],
                  onChanged: (val) => setState(() => _claseId = val),
                ),
              ],
              if (widget.usuario.rol == RolUsuario.familiar) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.cardBlue,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.primary.withAlpha(60)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Alumno(s) vinculados a este familiar *',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (widget.alumnos.isEmpty)
                        Text(
                          'No hay alumnos registrados todavía.',
                          style: TextStyle(
                            fontSize: context.letra(Letra.detalle),
                            color: AppColors.textSoft,
                          ),
                        )
                      else
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: widget.alumnos.map((alumno) {
                            final seleccionado = _alumnosIds.contains(
                              alumno.id,
                            );
                            return FilterChip(
                              label: Text(alumno.nombre),
                              selected: seleccionado,
                              onSelected: (val) {
                                setState(() {
                                  if (val) {
                                    _alumnosIds.add(alumno.id);
                                  } else {
                                    _alumnosIds.remove(alumno.id);
                                  }
                                });
                              },
                            );
                          }).toList(),
                        ),
                    ],
                  ),
                ),
              ],
              if (_errorDialogo != null) ...[
                const SizedBox(height: 12),
                Text(_errorDialogo!, style: const TextStyle(color: Colors.red)),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _guardando ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando...' : 'Guardar cambios'),
        ),
      ],
    );
  }
}

class _SelectorAvatarInicial extends StatelessWidget {
  const _SelectorAvatarInicial({
    required this.valorActual,
    required this.onChanged,
  });

  final String? valorActual;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.cardBlue,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withAlpha(60)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Avatar para el inicio de sesión (opcional)',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.primary,
                  ),
                ),
              ),
              if (valorActual != null)
                TextButton(
                  onPressed: () => onChanged(null),
                  child: const Text('Quitar'),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final animal in AvatarAnimal.todos)
                Tooltip(
                  message: animal.nombre,
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => onChanged(
                      valorActual == animal.valor ? null : animal.valor,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: valorActual == animal.valor
                              ? AppColors.primary
                              : Colors.transparent,
                          width: 3,
                        ),
                      ),
                      child: DibujoAnimal(animal: animal, size: 46),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
