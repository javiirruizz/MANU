import '../models/paso.dart';
import '../models/tarea.dart';
import '../models/tarea_predefinida.dart';
import 'arasaac_service.dart';
import 'tarea_repository.dart';

/// Marca de las tareas creadas por este botón (para poder reemplazarlas).
const creadorPrueba = 'prueba_centro';

/// Una tarea del centro en un día y hora de la semana.
class _Turno {
  const _Turno(
    this.tarea,
    this.pictograma,
    this.dias,
    this.hi,
    this.mi,
    this.hf,
    this.mf,
    this.alumnos,
  );

  final TareaPredefinida tarea;
  final String pictograma; // palabra que se busca en ARASAAC
  final List<int> dias; // DateTime.monday...
  final int hi, mi, hf, mf;
  final int alumnos; // cuántos alumnos la hacen cada vez
}

const _turnos = [
  _Turno(
    TareaPredefinida.reprografia,
    'fotocopiadora',
    [
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
    ],
    9,
    30,
    10,
    15,
    1,
  ),
  _Turno(
    TareaPredefinida.repartirMenu,
    'menú',
    [DateTime.monday],
    12,
    0,
    12,
    30,
    1,
  ),
  _Turno(
    TareaPredefinida.guiaVisita,
    'guía',
    [DateTime.wednesday],
    11,
    0,
    12,
    0,
    2,
  ),
];

/// Crea las tareas del centro (reprografía, repartir el menú y guía de la
/// visita) de esta semana, de lunes a viernes (si es fin de semana, de la
/// siguiente), y las reparte por turnos entre [alumnoIds]. Reemplaza las que
/// creó este botón antes. Devuelve cuántas tareas ha creado.
Future<int> cargarTareasCentroPrueba({
  required List<String> alumnoIds,
  TareaRepository? repositorio,
  DateTime? hoy,
}) async {
  if (alumnoIds.isEmpty) {
    return 0;
  }
  final repo = repositorio ?? TareaRepository();
  final pictos = await Future.wait(
    _turnos.map((t) => ArasaacService.instance.buscarId(t.pictograma)),
  );

  final ahora = hoy ?? DateTime.now();
  var lunes = DateTime(
    ahora.year,
    ahora.month,
    ahora.day,
  ).subtract(Duration(days: ahora.weekday - 1));
  if (ahora.weekday >= DateTime.saturday) {
    lunes = lunes.add(const Duration(days: 7));
  }

  final tareas = <Tarea>[];
  var turnoAlumno = 0;
  for (var n = 0; n < _turnos.length; n++) {
    final t = _turnos[n];
    for (final diaSemana in t.dias) {
      final dia = lunes.add(Duration(days: diaSemana - 1));
      final encargados = <String>{
        for (var k = 0; k < t.alumnos; k++)
          alumnoIds[(turnoAlumno + k) % alumnoIds.length],
      };
      turnoAlumno += t.alumnos;
      tareas.add(
        Tarea(
          id: '',
          nombre: t.tarea.nombre,
          descripcion: t.tarea.descripcion,
          fecha: dia,
          horario: 'mañana',
          horaInicio: DateTime(dia.year, dia.month, dia.day, t.hi, t.mi),
          horaFinal: DateTime(dia.year, dia.month, dia.day, t.hf, t.mf),
          aulaId: t.tarea.aula,
          creadaPor: creadorPrueba,
          alumnoIds: encargados.toList(),
          pasos: [
            for (var i = 0; i < t.tarea.pasos.length; i++)
              Paso(
                id: '${i + 1}',
                descripcion: t.tarea.pasos[i],
                orden: i + 1,
                pictogramaId: i == 0 ? pictos[n]?.toString() : null,
              ),
          ],
        ),
      );
    }
  }

  await repo.reemplazarTareasDe(creadorPrueba, tareas);
  return tareas.length;
}
