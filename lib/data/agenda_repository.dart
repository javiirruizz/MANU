import 'package:material_ui/material_ui.dart';
import '../core/app_colors.dart';
import '../models/meal_item.dart';
import '../models/opcion_animo.dart';

/// Fuente de datos de la agenda.
///
/// Por ahora devuelve datos de ejemplo. Cuando conectéis Firebase, solo hay
/// que cambiar el cuerpo de estos métodos (Cloud Firestore) sin tocar el
/// ViewModel ni las vistas.

class AgendaRepository {
  List<MealItem> getMeals() => const [
    MealItem(
      label: '1º PLATO',
      name: 'Lentejas con verduras',
      pictograma: 'lentejas',
      icon: Icons.restaurant_menu,
      iconColor: AppColors.orange,
      iconBackground: AppColors.orangeSoft,
    ),
    MealItem(
      label: '2º PLATO',
      name: 'Pechuga con patatas',
      pictograma: 'pollo',
      icon: Icons.dinner_dining,
      iconColor: AppColors.primary,
      iconBackground: AppColors.badge,
    ),
    MealItem(
      label: 'POSTRE',
      name: 'Plátano de Canarias',
      pictograma: 'plátano',
      icon: Icons.eco,
      iconColor: AppColors.green,
      iconBackground: AppColors.greenSoft,
    ),
  ];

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
