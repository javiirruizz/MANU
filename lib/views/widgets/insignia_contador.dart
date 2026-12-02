import 'package:material_ui/material_ui.dart';

class InsigniaContador extends StatefulWidget {
  const InsigniaContador({
    super.key,
    required this.crear,
    required this.child,
    this.etiqueta = 'sin leer',
  });

  final Stream<int> Function() crear;
  final Widget child;
  final String etiqueta; // lo que lee el lector de pantalla tras el número

  @override
  State<InsigniaContador> createState() => _InsigniaContadorState();
}

class _InsigniaContadorState extends State<InsigniaContador> {
  late final Stream<int> _stream = widget.crear();

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<int>(
      stream: _stream,
      builder: (context, snap) {
        final n = snap.data ?? 0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            widget.child,
            if (n > 0)
              Positioned(
                top: -8,
                right: -8,
                child: Semantics(
                  label: '$n ${widget.etiqueta}',
                  excludeSemantics: true,
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 30,
                      minHeight: 30,
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(15),
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: Text(
                      '$n',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}
