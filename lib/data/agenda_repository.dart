import 'package:material_ui/material_ui.dart';
import '../models/opcion_animo.dart';

/// Fuente de datos de la agenda.
///
/// Por ahora devuelve datos de ejemplo. Cuando conectéis Firebase, solo hay
/// que cambiar el cuerpo de estos métodos (Cloud Firestore) sin tocar el
/// ViewModel ni las vistas.

class AgendaRepository {
  String getReminder() =>
      'Traer el estuche de colores y agua fresca para el patio.';

  List<OpcionAnimo> getAnimos() => const [
    OpcionAnimo(
      id: 'contento',
      etiqueta: 'Contento',
      icono: Icons.sentiment_very_satisfied,
    ),
    OpcionAnimo(
      id: 'tranquilo',
      etiqueta: 'Tranquilo',
      icono: Icons.sentiment_satisfied,
    ),
    OpcionAnimo(
      id: 'preocupado',
      etiqueta: 'Preocupado',
      icono: Icons.sentiment_neutral,
    ),
    OpcionAnimo(
      id: 'enfadado',
      etiqueta: 'Enfadado',
      icono: Icons.sentiment_very_dissatisfied,
    ),
    OpcionAnimo(
      id: 'cansado',
      etiqueta: 'Cansado',
      icono: Icons.sentiment_dissatisfied,
    ),
  ];
}
