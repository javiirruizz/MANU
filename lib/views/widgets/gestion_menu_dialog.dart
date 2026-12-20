import 'package:material_ui/material_ui.dart';

import '../../core/app_colors.dart';
import '../../data/menu_repository.dart';
import '../../models/menu.dart';
import 'pictograma_imagen.dart';

class GestionMenuDialog extends StatefulWidget {
  const GestionMenuDialog({
    super.key,
    required this.repository,
    this.comedorId = 'comedor_principal',
  });

  final MenuRepository repository;
  final String comedorId;

  @override
  State<GestionMenuDialog> createState() => _GestionMenuDialogState();
}

class _GestionMenuDialogState extends State<GestionMenuDialog> {
  static const _diasSemana = [
    'Lunes',
    'Martes',
    'Miércoles',
    'Jueves',
    'Viernes',
  ];

  late final List<DateTime> _meses;
  late DateTime _mes;

  /// Días de lunes a viernes del mes elegido.
  List<DateTime> _dias = [];
  int _diaSeleccionado = 0;
  bool _guardando = false;

  final _p1Ctrl = TextEditingController();
  final _p2Ctrl = TextEditingController();
  final _postreCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _meses = [DateTime(hoy.year, hoy.month), DateTime(hoy.year, hoy.month + 1)];
    _cambiarMes(_meses.first);
  }

  @override
  void dispose() {
    _p1Ctrl.dispose();
    _p2Ctrl.dispose();
    _postreCtrl.dispose();
    super.dispose();
  }

  /// Elige [mes] y se coloca en hoy (o, en fin de semana, en el lunes de
  /// esta semana); si no está en ese mes, en su primer día de colegio.
  void _cambiarMes(DateTime mes) {
    final ultimo = DateTime(mes.year, mes.month + 1, 0).day;
    _mes = mes;
    _dias = [
      for (var d = 1; d <= ultimo; d++)
        if (DateTime(mes.year, mes.month, d).weekday <= DateTime.friday)
          DateTime(mes.year, mes.month, d),
    ];
    final hoy = DateTime.now();
    final inicioHoy = DateTime(hoy.year, hoy.month, hoy.day);
    final objetivo = hoy.weekday <= DateTime.friday
        ? inicioHoy
        : inicioHoy.subtract(Duration(days: hoy.weekday - 1));
    final i = _dias.indexOf(objetivo);
    _cargarDia(i < 0 ? 0 : i);
  }

  DateTime get _fechaSeleccionada => _dias[_diaSeleccionado];

  Future<void> _cargarDia(int index) async {
    setState(() {
      _diaSeleccionado = index;
    });

    final fecha = _fechaSeleccionada;
    final lista = await widget.repository.getMenus(
      widget.comedorId,
      desde: fecha,
      hasta: fecha.add(const Duration(days: 1)),
    );

    if (!mounted || fecha != _fechaSeleccionada) return;

    if (lista.isNotEmpty) {
      final m = lista.first;
      setState(() {
        _p1Ctrl.text = m.primerPlato.nombre;
        _p2Ctrl.text = m.segundoPlato.nombre;
        _postreCtrl.text = m.postre.nombre;
      });
    } else {
      setState(() {
        _p1Ctrl.clear();
        _p2Ctrl.clear();
        _postreCtrl.clear();
      });
    }
  }

  /// Guarda el día y pasa al siguiente, para ir rellenando el mes entero.
  Future<void> _guardar() async {
    if (_p1Ctrl.text.trim().isEmpty &&
        _p2Ctrl.text.trim().isEmpty &&
        _postreCtrl.text.trim().isEmpty) {
      return;
    }

    setState(() => _guardando = true);
    final fecha = _fechaSeleccionada;

    final menu = Menu(
      id: widget.repository.buildDocId(widget.comedorId, fecha),
      comedorId: widget.comedorId,
      fecha: fecha,
      primerPlato: PlatoMenu(nombre: _p1Ctrl.text.trim()),
      segundoPlato: PlatoMenu(nombre: _p2Ctrl.text.trim()),
      postre: PlatoMenu(nombre: _postreCtrl.text.trim()),
    );

    await widget.repository.guardarMenuDia(menu);

    if (!mounted) return;
    setState(() => _guardando = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Menú del ${_diasSemana[fecha.weekday - 1]} ${fecha.day} guardado',
        ),
        backgroundColor: AppColors.green,
      ),
    );
    if (_diaSeleccionado < _dias.length - 1) {
      _cargarDia(_diaSeleccionado + 1);
    }
  }

  /// Un plato: el nombre y, al lado, el pictograma que se pondrá solo
  /// (primero los propios del colegio y, si no hay, ARASAAC).
  Widget _campoPlato({
    required String etiqueta,
    required TextEditingController controller,
  }) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            decoration: InputDecoration(
              labelText: etiqueta,
              border: const OutlineInputBorder(),
              isDense: true,
            ),
          ),
        ),
        const SizedBox(width: 10),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, valor, _) => PictogramaImagen(
            key: ValueKey(valor.text.trim()),
            consulta: valor.text.trim(),
            size: 52,
            iconoReserva: Icons.restaurant,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final hoy = DateTime.now();
    return AlertDialog(
      title: const Text('Menú del mes'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<DateTime>(
                segments: [
                  for (final m in _meses)
                    ButtonSegment(
                      value: m,
                      label: Text(
                        m.month == hoy.month ? 'Este mes' : 'El mes que viene',
                      ),
                    ),
                ],
                selected: {_mes},
                onSelectionChanged: (v) => _cambiarMes(v.first),
              ),
              const SizedBox(height: 12),
              // Todos los días de colegio del mes
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _dias.length; i++)
                    ChoiceChip(
                      label: Text(
                        '${_diasSemana[_dias[i].weekday - 1].substring(0, 2)} '
                        '${_dias[i].day}',
                      ),
                      selected: _diaSeleccionado == i,
                      onSelected: (_) => _cargarDia(i),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              _campoPlato(etiqueta: 'Primer plato', controller: _p1Ctrl),
              const SizedBox(height: 12),
              _campoPlato(etiqueta: 'Segundo plato', controller: _p2Ctrl),
              const SizedBox(height: 12),
              _campoPlato(etiqueta: 'Postre', controller: _postreCtrl),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cerrar'),
        ),
        ElevatedButton(
          onPressed: _guardando ? null : _guardar,
          child: Text(_guardando ? 'Guardando...' : 'Guardar día'),
        ),
      ],
    );
  }
}
