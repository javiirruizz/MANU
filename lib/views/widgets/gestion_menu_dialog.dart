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

  late DateTime _lunesActual;
  int _diaSeleccionado = 0; // 0 = Lunes ... 4 = Viernes
  bool _guardando = false;

  final _p1Ctrl = TextEditingController();
  final _p2Ctrl = TextEditingController();
  final _postreCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final hoy = DateTime.now();
    _lunesActual = DateTime(
      hoy.year,
      hoy.month,
      hoy.day,
    ).subtract(Duration(days: hoy.weekday - 1));
    if (hoy.weekday >= 1 && hoy.weekday <= 5) {
      _diaSeleccionado = hoy.weekday - 1;
    }
    _cargarDia(_diaSeleccionado);
  }

  @override
  void dispose() {
    _p1Ctrl.dispose();
    _p2Ctrl.dispose();
    _postreCtrl.dispose();
    super.dispose();
  }

  DateTime get _fechaSeleccionada =>
      _lunesActual.add(Duration(days: _diaSeleccionado));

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

    if (!mounted) return;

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

  Future<void> _guardar() async {
    if (_p1Ctrl.text.trim().isEmpty &&
        _p2Ctrl.text.trim().isEmpty &&
        _postreCtrl.text.trim().isEmpty) {
      return;
    }

    setState(() => _guardando = true);

    final menu = Menu(
      id: widget.repository.buildDocId(widget.comedorId, _fechaSeleccionada),
      comedorId: widget.comedorId,
      fecha: _fechaSeleccionada,
      primerPlato: PlatoMenu(nombre: _p1Ctrl.text.trim()),
      segundoPlato: PlatoMenu(nombre: _p2Ctrl.text.trim()),
      postre: PlatoMenu(nombre: _postreCtrl.text.trim()),
    );

    await widget.repository.guardarMenuDia(menu);

    if (!mounted) return;
    // Se cierra la ventana y se avisa en la pantalla de debajo
    final mensajero = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    mensajero.showSnackBar(
      SnackBar(
        content: Text('Menú del ${_diasSemana[_diaSeleccionado]} guardado'),
        backgroundColor: AppColors.green,
      ),
    );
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
    return AlertDialog(
      title: const Text('Gestión del Menú Semanal'),
      content: SizedBox(
        width: 520,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Selector de día de la semana (Lunes a Viernes)
              Wrap(
                spacing: 6,
                children: List.generate(_diasSemana.length, (i) {
                  final fechaDia = _lunesActual.add(Duration(days: i));
                  return ChoiceChip(
                    label: Text('${_diasSemana[i]} ${fechaDia.day}'),
                    selected: _diaSeleccionado == i,
                    onSelected: (_) => _cargarDia(i),
                  );
                }),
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
