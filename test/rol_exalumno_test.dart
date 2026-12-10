import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/usuario.dart';

const exalumno = Usuario(id: 'ex_1', nombreUsuario: 'antonio', nombre: 'Antonio', rol: RolUsuario.exalumno);

/// Los usuarios de ejemplo más un exalumno, sin Firebase.
class _RepositorioConExalumno extends UsuarioRepository {
  @override
  Future<List<Usuario>> listarUsuarios({RolUsuario? filtroRol}) async {
    return [...await super.listarUsuarios(filtroRol: filtroRol), exalumno];
  }
}

void main() {
  group('Rol exalumno', () {
    test('tiene la misma agenda y permisos que un alumno', () {
      expect(exalumno.tieneAgenda, isTrue);
      expect(exalumno.permisos, PermisoUsuario.permisosPorDefecto(RolUsuario.alumno));
      expect(exalumno.tienePermiso(PermisoUsuario.crearTareasPropias), isTrue);
    });

    test('no depende del consentimiento de la familia', () {
      expect(exalumno.necesitaConsentimientoFamiliar, isFalse);
      expect(const Usuario(id: 'a', nombreUsuario: 'a', nombre: 'A', rol: RolUsuario.alumno).necesitaConsentimientoFamiliar, isTrue);
    });

    test('se guarda y se lee con su rol', () {
      final leido = Usuario.fromMap('ex_1', exalumno.toMap());

      expect(leido.rol, RolUsuario.exalumno);
      expect(leido.tienePermiso(PermisoUsuario.crearTareasPropias), isTrue);
    });

    test('aparece en la lista de alumnos para asignarle tareas', () async {
      final alumnos = await _RepositorioConExalumno().getAlumnos();

      expect(alumnos.map((u) => u.id), containsAll(['alum_1', 'ex_1']));
      expect(alumnos.map((u) => u.id), isNot(contains('fam_1')));
    });
  });
}
