import 'package:flutter/material.dart';

import '../../core/app_colors.dart';
import '../../models/pictograma_clave.dart';
import 'pictograma_imagen.dart';

/// Selector visual de 4 pictogramas sobre un catálogo de 10 opciones en 5x2.
class PictogramaPasswordPad extends StatelessWidget {
  const PictogramaPasswordPad({
    super.key,
    required this.secuencia,
    required this.onChanged,
    this.compacto = false,
  });

  final List<PictogramaClave> secuencia;
  final ValueChanged<List<PictogramaClave>> onChanged;
  final bool compacto;

  void _pulsar(PictogramaClave p) {
    if (secuencia.length >= PictogramaClave.longitudSecuencia) return;
    onChanged([...secuencia, p]);
  }

  void _borrarUltimo() {
    if (secuencia.isEmpty) return;
    onChanged(secuencia.sublist(0, secuencia.length - 1));
  }

  void _limpiar() {
    if (secuencia.isEmpty) return;
    onChanged(const []);
  }

  @override
  Widget build(BuildContext context) {
    final slotSize = compacto ? 50.0 : 66.0;
    final gridPictoSize = compacto ? 38.0 : 54.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Indicador de los 4 huecos seleccionados + controles en la misma fila
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: compacto ? 10 : 16,
            vertical: compacto ? 8 : 10,
          ),
          decoration: BoxDecoration(
            color: AppColors.cardBlue,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: secuencia.length == PictogramaClave.longitudSecuencia
                  ? AppColors.greenDark
                  : AppColors.primary.withAlpha(80),
              width: 2,
            ),
          ),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 8,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (int i = 0; i < PictogramaClave.longitudSecuencia; i++)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Container(
                        width: slotSize,
                        height: slotSize,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: i < secuencia.length
                                ? AppColors.primary
                                : AppColors.divider,
                            width: i == secuencia.length ? 2.5 : 1.5,
                          ),
                        ),
                        child: i < secuencia.length
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  PictogramaImagen(
                                    consulta: secuencia[i].consultaArasaac,
                                    size: slotSize * 0.56,
                                    iconoReserva: secuencia[i].iconoReserva,
                                  ),
                                  Text(
                                    secuencia[i].nombre,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: compacto ? 9 : 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              )
                            : Center(
                                child: Text(
                                  '${i + 1}',
                                  style: TextStyle(
                                    fontSize: compacto ? 16 : 22,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textSoft,
                                  ),
                                ),
                              ),
                      ),
                    ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${secuencia.length}/${PictogramaClave.longitudSecuencia}',
                    style: TextStyle(
                      fontSize: compacto ? 14 : 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primary,
                    ),
                  ),
                  if (secuencia.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    TextButton.icon(
                      onPressed: _borrarUltimo,
                      icon: const Icon(Icons.backspace_outlined, size: 20),
                      label: const Text('Borrar'),
                    ),
                    TextButton(
                      onPressed: _limpiar,
                      child: const Text('Limpiar'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: compacto ? 8 : 12),

        // Cuadrícula 5x2 (5 columnas x 2 filas = 10 pictogramas sin scroll)
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: PictogramaClave.catalogo.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 5,
            mainAxisSpacing: compacto ? 6 : 10,
            crossAxisSpacing: compacto ? 6 : 10,
            childAspectRatio: compacto ? 0.95 : 1.15,
          ),
          itemBuilder: (context, index) {
            final item = PictogramaClave.catalogo[index];
            final completo =
                secuencia.length >= PictogramaClave.longitudSecuencia;

            return Material(
              color: completo ? AppColors.background : AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: completo ? null : () => _pulsar(item),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: completo
                          ? AppColors.divider
                          : AppColors.primary.withAlpha(90),
                      width: 2,
                    ),
                  ),
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      PictogramaImagen(
                        consulta: item.consultaArasaac,
                        size: gridPictoSize,
                        iconoReserva: item.iconoReserva,
                        opacidad: completo ? 0.45 : 1.0,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.nombre,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: compacto ? 11 : 15,
                          fontWeight: FontWeight.w800,
                          color: completo
                              ? AppColors.textSoft
                              : AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}