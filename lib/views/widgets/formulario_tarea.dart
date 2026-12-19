import 'package:material_ui/material_ui.dart';

import '../../core/app_theme.dart';
import '../../core/tamanos.dart';
import '../../models/invitacion_plan.dart';
import 'pictograma_imagen.dart';

/// Piezas comunes de las ventanas "Nueva tarea" y "Nueva actividad" del
/// alumno, para que las dos se vean y funcionen igual.

/// La hora como "16:05".
String textoHora(TimeOfDay t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

/// Abre el reloj para elegir la hora. Se usa en toda la agenda para que
/// siempre salga igual: en formato 24 horas y con la misma pregunta.
Future<TimeOfDay?> elegirHora(
  BuildContext context, {
  required TimeOfDay inicial,
  required bool esInicio,
}) {
  return showTimePicker(
    context: context,
    initialTime: inicial,
    helpText: esInicio ? '¿A qué hora empieza?' : '¿A qué hora termina?',
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
      child: child!,
    ),
  );
}

/// Abre el calendario para elegir un día. Igual en toda la agenda.
Future<DateTime?> elegirFecha(
  BuildContext context, {
  required DateTime inicial,
  required DateTime primera,
  required DateTime ultima,
  String? ayuda,
}) {
  return showDatePicker(
    context: context,
    initialDate: inicial,
    firstDate: primera,
    lastDate: ultima,
    helpText: ayuda ?? '¿Qué día?',
  );
}

/// Estilo de las etiquetas ("¿Qué vas a hacer?", "Empieza"...).
TextStyle estiloEtiquetaFormulario(BuildContext context) {
  return TextStyle(
    fontSize: context.letra(Letra.normal),
    fontWeight: FontWeight.w800,
    color: context.palette.textDark,
  );
}

/// Ventana sobre la agenda con el formulario dentro.
class VentanaFormulario extends StatelessWidget {
  const VentanaFormulario({
    super.key,
    required this.titulo,
    required this.children,
    this.icono = Icons.add_circle_outline,
  });

  final String titulo;
  final IconData icono;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(26)),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.medida(620)),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(icono, color: p.primary, size: context.medida(38)),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      titulo,
                      style: TextStyle(
                        fontSize: context.letra(Letra.destacado),
                        fontWeight: FontWeight.w800,
                        color: p.textDark,
                      ),
                    ),
                  ),
                ],
              ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }
}

/// El dibujo (sale solo al escribir) y el campo "¿Qué vas a hacer?".
class CampoNombreConDibujo extends StatelessWidget {
  const CampoNombreConDibujo({
    super.key,
    required this.controller,
    required this.consulta,
    required this.hint,
    this.enabled = true,
    this.autofocus = true,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String consulta;
  final String hint;
  final bool enabled;
  final bool autofocus;
  final VoidCallback? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Container(
          width: context.medida(110),
          height: context.medida(110),
          decoration: BoxDecoration(
            color: p.cardTint,
            borderRadius: BorderRadius.circular(16),
          ),
          alignment: Alignment.center,
          child: consulta.isEmpty
              ? Icon(
                  Icons.image_outlined,
                  size: context.medida(48),
                  color: p.textSoft,
                )
              : PictogramaImagen(
                  key: ValueKey(consulta),
                  consulta: consulta,
                  size: context.medida(96),
                ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '¿Qué vas a hacer?',
                style: estiloEtiquetaFormulario(context),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: controller,
                autofocus: autofocus,
                enabled: enabled,
                textCapitalization: TextCapitalization.sentences,
                style: TextStyle(fontSize: context.letra(Letra.normal)),
                decoration: InputDecoration(
                  hintText: hint,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onSubmitted: (_) => onSubmitted?.call(),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Campo "¿Dónde? (si quieres)".
class CampoLugar extends StatelessWidget {
  const CampoLugar({
    super.key,
    required this.controller,
    required this.hint,
    this.enabled = true,
  });

  final TextEditingController controller;
  final String hint;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('¿Dónde? (si quieres)', style: estiloEtiquetaFormulario(context)),
        const SizedBox(height: 6),
        TextField(
          controller: controller,
          enabled: enabled,
          maxLength: InvitacionPlan.maxTexto,
          textCapitalization: TextCapitalization.sentences,
          style: TextStyle(fontSize: context.letra(Letra.normal)),
          decoration: InputDecoration(
            hintText: hint,
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
          ),
        ),
      ],
    );
  }
}

/// Botones "Empieza" y "Termina": al pulsarlos se elige la hora.
class BotonesHora extends StatelessWidget {
  const BotonesHora({
    super.key,
    required this.inicio,
    required this.fin,
    required this.onElegir,
    this.enabled = true,
  });

  final TimeOfDay inicio;
  final TimeOfDay fin;
  final void Function(bool esInicio) onElegir;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget boton(String etiqueta, TimeOfDay hora, bool esInicio) {
      return Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              etiqueta,
              style: estiloEtiquetaFormulario(context),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: enabled ? () => onElegir(esInicio) : null,
              icon: Icon(Icons.schedule, size: context.medida(28)),
              label: Text(
                textoHora(hora),
                style: TextStyle(
                  fontSize: context.letra(Letra.destacado),
                  fontWeight: FontWeight.w800,
                ),
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: Size.fromHeight(context.medida(64)),
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        boton('Empieza', inicio, true),
        const SizedBox(width: 14),
        boton('Termina', fin, false),
      ],
    );
  }
}

/// Texto rojo con el error del formulario.
class ErrorFormulario extends StatelessWidget {
  const ErrorFormulario(this.texto, {super.key});

  final String texto;

  @override
  Widget build(BuildContext context) {
    return Text(
      texto,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: context.letra(Letra.detalle),
        fontWeight: FontWeight.w700,
        color: Colors.red.shade700,
      ),
    );
  }
}

/// Botones "Cancelar" y "AÑADIR" (o el texto que se pase).
class BotonesGuardar extends StatelessWidget {
  const BotonesGuardar({
    super.key,
    required this.guardando,
    required this.onCancelar,
    required this.onGuardar,
    this.texto = 'AÑADIR',
  });

  final bool guardando;
  final VoidCallback onCancelar;
  final VoidCallback? onGuardar; // null: no se puede guardar todavía
  final String texto;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: guardando ? null : onCancelar,
            style: OutlinedButton.styleFrom(
              minimumSize: Size.fromHeight(context.medida(64)),
            ),
            child: Text(
              'Cancelar',
              style: TextStyle(fontSize: context.letra(Letra.normal)),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 2,
          child: FilledButton.icon(
            onPressed: guardando ? null : onGuardar,
            icon: guardando
                ? SizedBox(
                    width: context.medida(24),
                    height: context.medida(24),
                    child: const CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.white,
                    ),
                  )
                : Icon(Icons.check, size: context.medida(30)),
            label: Text(
              texto,
              style: TextStyle(
                fontSize: context.letra(Letra.normal),
                fontWeight: FontWeight.w800,
              ),
            ),
            style: FilledButton.styleFrom(
              backgroundColor: p.greenDark,
              minimumSize: Size.fromHeight(context.medida(64)),
            ),
          ),
        ),
      ],
    );
  }
}
