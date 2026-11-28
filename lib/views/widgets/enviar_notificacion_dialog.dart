import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/app_colors.dart';
import '../../data/notificacion_repository.dart';
import '../../data/pictograma_repository.dart';
import '../../models/notificacion.dart';
import '../../models/pictograma.dart';
import '../../models/usuario.dart';
import 'pictograma_selector_dialog.dart';

enum DestinoNotificacion { alumno, familiares }

class EnviarNotificacionDialog extends StatefulWidget {
  const EnviarNotificacionDialog({
    super.key,
    required this.tutorId,
    required this.tutorNombre,
  });

  final String tutorId;
  final String tutorNombre;

  @override
  State<EnviarNotificacionDialog> createState() =>
      _EnviarNotificacionDialogState();
}

class _EnviarNotificacionDialogState extends State<EnviarNotificacionDialog> {
  final _mensajeCtrl = TextEditingController();
  final _notiService = NotificacionService();
  final _pictoRepo = PictogramaRepository(
    firestore: FirebaseFirestore.instance,
  );

  DestinoNotificacion _destino = DestinoNotificacion.alumno;
  List<Usuario> _alumnos = [];
  List<Usuario> _familiares = [];
  String? _alumnoSeleccionadoId;
  Pictograma? _pictogramaSeleccionado;
  bool _cargandoDatos = true;
  bool _enviando = false;

  static const _plantillasAlumno = [
    'Es hora de recoger',
    'Vamos al comedor',
    'Ven un momento con el profe',
    '¡Muy buen trabajo!',
  ];

  static const _plantillasFamiliares = [
    'Recordatorio de reunión o tutoría',
    'Hoy ha trabajado muy bien en clase',
    'Revisar agenda / autorización pendiente',
    'Traer material para mañana',
  ];

  @override
  void initState() {
    super.initState();
    _cargarUsuarios();
  }

  @override
  void dispose() {
    _mensajeCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarUsuarios() async {
    final snap = await FirebaseFirestore.instance
        .collection('usuarios')
        .where('estado', isEqualTo: EstadoCuenta.activa.name)
        .get();

    final usuarios = snap.docs
        .map((d) => Usuario.fromMap(d.id, d.data()))
        .toList();

    final alumnos = usuarios
        .where((u) => u.rol == RolUsuario.alumno)
        .toList()
      ..sort((a, b) => a.nombre.compareTo(b.nombre));

    final familiares = usuarios
        .where((u) => u.rol == RolUsuario.familiar)
        .toList();

    if (!mounted) return;
    setState(() {
      _alumnos = alumnos;
      _familiares = familiares;
      if (alumnos.isNotEmpty) {
        _alumnoSeleccionadoId = alumnos.first.id;
      }
      _cargandoDatos = false;
    });
  }

  List<Usuario> _familiaresDelAlumno(String? alumnoId) {
    if (alumnoId == null) return const [];
    return _familiares
        .where((f) => f.alumnoIds.contains(alumnoId))
        .toList();
  }

  Future<void> _seleccionarPictograma() async {
    final elegido = await showDialog<Pictograma>(
      context: context,
      builder: (_) => PictogramaSelectorDialog(
        repository: _pictoRepo,
        consultaInicial: _mensajeCtrl.text.trim(),
      ),
    );
    if (elegido != null && mounted) {
      setState(() => _pictogramaSeleccionado = elegido);
    }
  }

  Future<void> _enviar() async {
    final texto = _mensajeCtrl.text.trim();
    if (_alumnoSeleccionadoId == null || texto.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Selecciona un alumno y escribe un mensaje.'),
        ),
      );
      return;
    }

    final esParaFamiliares = _destino == DestinoNotificacion.familiares;
    final familiaresDestino = _familiaresDelAlumno(_alumnoSeleccionadoId);

    if (esParaFamiliares && familiaresDestino.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Este alumno no tiene ningún familiar vinculado en el sistema.',
          ),
        ),
      );
      return;
    }

    setState(() => _enviando = true);

    final alumno = _alumnos.firstWhere((a) => a.id == _alumnoSeleccionadoId);
    final ahora = DateTime.now();

    final aviso = Notificacion(
      idNotificacion: '',
      idAlumnos: esParaFamiliares ? const [] : [_alumnoSeleccionadoId!],
      idFamiliares: esParaFamiliares
          ? familiaresDestino.map((f) => f.id).toList()
          : const [],
      fecha: ahora,
      hora: ahora,
      titulo: esParaFamiliares
          ? 'Aviso sobre ${alumno.nombre} (${widget.tutorNombre})'
          : 'Aviso de ${widget.tutorNombre}',
      mensaje: texto,
      pictogramaId: esParaFamiliares
          ? null
          : _pictogramaSeleccionado?.idPictograma,
      pictogramaUrl: esParaFamiliares
          ? null
          : _pictogramaSeleccionado?.urlResuelta,
      emisorId: widget.tutorId,
      emisorNombre: widget.tutorNombre,
      urgente: true,
    );

    await _notiService.guardarNotificacionEnBD(aviso);

    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          esParaFamiliares
              ? 'Aviso enviado al buzón de ${familiaresDestino.length} familiar(es).'
              : 'Aviso urgente enviado al dispositivo del alumno.',
        ),
        backgroundColor: AppColors.green,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final esParaFamiliares = _destino == DestinoNotificacion.familiares;
    final familiaresVinculados = _familiaresDelAlumno(_alumnoSeleccionadoId);
    final plantillas = esParaFamiliares
        ? _plantillasFamiliares
        : _plantillasAlumno;

    return AlertDialog(
      title: Row(
        children: [
          Icon(
            esParaFamiliares
                ? Icons.mark_email_unread_outlined
                : Icons.notifications_active,
            color: AppColors.primary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              esParaFamiliares
                  ? 'Enviar aviso al buzón familiar'
                  : 'Enviar aviso urgente a alumno',
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: _cargandoDatos
            ? const SizedBox(
                height: 120,
                child: Center(child: CircularProgressIndicator()),
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 0. Selector de destinatario (Alumno o Familiares)
                    SegmentedButton<DestinoNotificacion>(
                      segments: const [
                        ButtonSegment(
                          value: DestinoNotificacion.alumno,
                          label: Text('Alumno'),
                          icon: Icon(Icons.person_outline),
                        ),
                        ButtonSegment(
                          value: DestinoNotificacion.familiares,
                          label: Text('Familiares'),
                          icon: Icon(Icons.family_restroom),
                        ),
                      ],
                      selected: {_destino},
                      onSelectionChanged: (val) {
                        setState(() {
                          _destino = val.first;
                          _mensajeCtrl.clear();
                        });
                      },
                    ),
                    const SizedBox(height: 14),

                    // 1. Selector de alumno
                    DropdownButtonFormField<String>(
                      initialValue: _alumnoSeleccionadoId,
                      decoration: InputDecoration(
                        labelText: esParaFamiliares
                            ? 'Alumno (se enviará a sus familiares) *'
                            : 'Alumno destinatario *',
                        border: const OutlineInputBorder(),
                        prefixIcon: const Icon(Icons.person),
                      ),
                      items: _alumnos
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

                    if (esParaFamiliares && _alumnoSeleccionadoId != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: familiaresVinculados.isEmpty
                              ? Colors.orange.shade50
                              : AppColors.cardBlue,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          familiaresVinculados.isEmpty
                              ? 'Este alumno no tiene familiares vinculados.'
                              : 'Destinatarios: ${familiaresVinculados.map((f) => f.nombre).join(', ')}',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: familiaresVinculados.isEmpty
                                ? Colors.orange.shade900
                                : AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

                    // 2. Mensajes rápidos adaptados al destino
                    const Text(
                      'Mensajes rápidos:',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: plantillas
                          .map(
                            (plantilla) => ActionChip(
                              label: Text(plantilla),
                              onPressed: () {
                                setState(() {
                                  _mensajeCtrl.text = plantilla;
                                });
                              },
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 14),

                    // 3. Cuerpo del aviso
                    TextField(
                      controller: _mensajeCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: esParaFamiliares
                            ? 'Mensaje para los familiares *'
                            : 'Mensaje del recordatorio *',
                        hintText: esParaFamiliares
                            ? 'Ej. Mañana tenemos excursión, traer mochila y gorra'
                            : 'Ej. Recoge la mochila, nos vamos al patio',
                        border: const OutlineInputBorder(),
                      ),
                    ),

                    // 4. Pictograma de ARASAAC (solo para avisos al alumno)
                    if (!esParaFamiliares) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.cardBlue,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: _pictogramaSeleccionado != null
                                  ? ClipRRect(
                                      borderRadius: BorderRadius.circular(10),
                                      child: Image.network(
                                        _pictogramaSeleccionado!.urlResuelta,
                                        fit: BoxFit.cover,
                                      ),
                                    )
                                  : const Icon(
                                      Icons.image_search,
                                      color: AppColors.primary,
                                      size: 32,
                                    ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Pictograma de apoyo (ARASAAC)',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    _pictogramaSeleccionado?.nombre ??
                                        'Ninguno seleccionado',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSoft,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _seleccionarPictograma,
                              icon: const Icon(Icons.add_photo_alternate),
                              label: const Text('Elegir'),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: _enviando ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed:
              _enviando || (esParaFamiliares && familiaresVinculados.isEmpty)
                  ? null
                  : _enviar,
          icon: const Icon(Icons.send),
          label: Text(_enviando ? 'Enviando...' : 'Enviar aviso'),
        ),
      ],
    );
  }
}