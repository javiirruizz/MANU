import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:manu/data/amistad_repository.dart';
import 'package:manu/data/consentimiento_repository.dart';
import 'package:manu/data/galeria_repository.dart';
import 'package:manu/data/usuario_repository.dart';
import 'package:manu/models/estado_acceso_tiempo_libre.dart';
import 'package:manu/models/tipo_consentimiento.dart';
import 'package:manu/models/usuario.dart';

void main() {
  final ahora = DateTime(2026, 12, 14, 18, 0);
  const urlFoto = 'https://res.cloudinary.com/k4v88xwh/image/upload/galeria/ana/1.jpg';

  Usuario alumno(
    String id, {
    EstadoAccesoTiempoLibre acceso = EstadoAccesoTiempoLibre.aprobado,
  }) => Usuario(
    id: id,
    nombreUsuario: id,
    nombre: id.toUpperCase(),
    rol: RolUsuario.alumno,
    accesoTiempoLibre: acceso,
  );

  final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 0]);
  final jpg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0, 0, 0, 0]);
  final webp = Uint8List.fromList([0x52, 0x49, 0x46, 0x46, 0, 0, 0, 0, 0x57, 0x45, 0x42, 0x50]);

  late UsuarioRepository usuarios;
  late ConsentimientoRepository consentimientos;
  late AmistadRepository amistades;
  late GaleriaRepository galeria;
  late Usuario familiar;

  final ana = alumno('ana');
  final beto = alumno('beto');
  final carla = alumno('carla');

  setUp(() async {
    usuarios = UsuarioRepository();
    consentimientos = ConsentimientoRepository(usuarios: usuarios);
    amistades = AmistadRepository(ahora: () => ahora);
    galeria = GaleriaRepository(
      consentimientos: consentimientos,
      amistades: amistades,
      ahora: () => ahora,
    );
    familiar = (await usuarios.obtenerUsuarioPorId('fam_1'))!;
  });

  Future<void> conceder(String alumnoId, List<TipoConsentimiento> tipos) async {
    final fam = familiar.copyWith(alumnoIds: [alumnoId]);
    for (final tipo in tipos) {
      await consentimientos.cambiarPorFamilia(
        familiar: fam,
        alumnoId: alumnoId,
        tipo: tipo,
        conceder: true,
      );
    }
  }

  Future<void> hacerAmigos(Usuario a, Usuario b) async {
    final s = await amistades.enviarSolicitud(de: a, para: b);
    await amistades.responderSolicitud(solicitud: s, yo: b, aceptar: true);
  }

  group('HU 41 - Archivos admitidos', () {
    test('admite JPG, PNG y WebP de verdad', () {
      expect(() => GaleriaRepository.validarArchivo(nombre: 'a.jpg', bytes: jpg), returnsNormally);
      expect(() => GaleriaRepository.validarArchivo(nombre: 'a.JPEG', bytes: jpg), returnsNormally);
      expect(() => GaleriaRepository.validarArchivo(nombre: 'a.png', bytes: png), returnsNormally);
      expect(() => GaleriaRepository.validarArchivo(nombre: 'a.webp', bytes: webp), returnsNormally);
    });

    test('rechaza un archivo no admitido', () {
      expect(
        () => GaleriaRepository.validarArchivo(nombre: 'programa.exe', bytes: png),
        throwsA(isA<GaleriaException>()),
      );
      expect(
        () => GaleriaRepository.validarArchivo(nombre: 'notas.pdf', bytes: Uint8List.fromList([0x25, 0x50, 0x44, 0x46])),
        throwsA(isA<GaleriaException>()),
      );
    });

    test('rechaza un archivo que dice ser foto pero no lo es', () {
      final texto = Uint8List.fromList('esto no es una foto'.codeUnits);
      expect(
        () => GaleriaRepository.validarArchivo(nombre: 'foto.jpg', bytes: texto),
        throwsA(isA<GaleriaException>()),
      );
      // Foto real con el nombre de otro tipo
      expect(
        () => GaleriaRepository.validarArchivo(nombre: 'foto.png', bytes: jpg),
        throwsA(isA<GaleriaException>()),
      );
    });

    test('rechaza archivos vacíos o demasiado grandes', () {
      expect(
        () => GaleriaRepository.validarArchivo(nombre: 'a.png', bytes: Uint8List(0)),
        throwsA(isA<GaleriaException>()),
      );
      final grande = Uint8List(GaleriaRepository.maxBytes + 1)..setAll(0, png);
      expect(
        () => GaleriaRepository.validarArchivo(nombre: 'a.png', bytes: grande),
        throwsA(isA<GaleriaException>()),
      );
    });
  });

  group('HU 41 - Quién puede subir', () {
    test('sin permiso de la familia no se puede subir', () async {
      await expectLater(
        galeria.subirFoto(autor: ana, url: urlFoto),
        throwsA(isA<GaleriaException>()),
      );
    });

    test('sin acceso a Mi tiempo libre no se puede subir', () async {
      final sinAcceso = alumno('ana', acceso: EstadoAccesoTiempoLibre.sinSolicitar);
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await expectLater(
        galeria.subirFoto(autor: sinAcceso, url: urlFoto),
        throwsA(isA<GaleriaException>()),
      );
      expect(await galeria.puedeUsarGaleria(sinAcceso), isFalse);
    });

    test('con acceso y permiso se puede subir', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      expect(await galeria.puedeUsarGaleria(ana), isTrue);
    });
  });

  group('HU 41 - Galería personal', () {
    test('una foto sin etiquetas solo la ve quien la sube', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);

      final r = await galeria.subirFoto(autor: ana, url: urlFoto, tareaNombre: 'Parque');

      expect(r.foto.esPrivada, isTrue);
      final deAna = await galeria.streamMisFotos('ana').first;
      expect(deAna.map((f) => f.id), [r.foto.id]);
      expect(await galeria.streamFotosEtiquetado('beto').first, isEmpty);
      expect(await galeria.streamMisFotos('beto').first, isEmpty);
      expect(r.foto.puedeVer('ana'), isTrue);
      expect(r.foto.puedeVer('beto'), isFalse);
    });
  });

  group('HU 41 - Etiquetar y galería compartida', () {
    test('un amigo con permisos ve solo las fotos en las que está etiquetado', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await conceder('beto', [TipoConsentimiento.etiquetado]);
      await hacerAmigos(ana, beto);

      final etiquetada = await galeria.subirFoto(autor: ana, url: urlFoto, etiquetar: [beto]);
      final privada = await galeria.subirFoto(autor: ana, url: urlFoto);

      expect(etiquetada.sinPermiso, isEmpty);
      expect(etiquetada.foto.esCompartida, isTrue);
      final deBeto = await galeria.streamFotosEtiquetado('beto').first;
      expect(deBeto.map((f) => f.id), [etiquetada.foto.id]);
      expect(deBeto.any((f) => f.id == privada.foto.id), isFalse);
      // Ana ve las dos
      expect((await galeria.streamMisFotos('ana').first).length, 2);
    });

    test('no se etiqueta a quien no tiene permiso de etiquetado', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await hacerAmigos(ana, beto); // Beto: sin permiso de etiquetado

      final r = await galeria.subirFoto(autor: ana, url: urlFoto, etiquetar: [beto]);

      expect(r.sinPermiso, ['BETO']);
      expect(r.foto.esPrivada, isTrue);
      expect(await galeria.streamFotosEtiquetado('beto').first, isEmpty);
    });

    test('no se etiqueta a quien no es amigo', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await conceder('carla', [TipoConsentimiento.etiquetado]);

      final r = await galeria.subirFoto(autor: ana, url: urlFoto, etiquetar: [carla]);

      expect(r.sinPermiso, ['CARLA']);
      expect(await galeria.streamFotosEtiquetado('carla').first, isEmpty);
    });

    test('quien revoca el etiquetado deja de poder ser etiquetado en fotos nuevas', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await conceder('beto', [TipoConsentimiento.etiquetado]);
      await hacerAmigos(ana, beto);
      expect(await galeria.puedeEtiquetar(autor: ana, amigo: beto), isTrue);

      await consentimientos.cambiarPorFamilia(
        familiar: familiar.copyWith(alumnoIds: ['beto']),
        alumnoId: 'beto',
        tipo: TipoConsentimiento.etiquetado,
        conceder: false,
      );

      expect(await galeria.puedeEtiquetar(autor: ana, amigo: beto), isFalse);
    });

    test('un etiquetado puede quitarse de la foto y deja de verla', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await conceder('beto', [TipoConsentimiento.etiquetado]);
      await hacerAmigos(ana, beto);
      final r = await galeria.subirFoto(autor: ana, url: urlFoto, etiquetar: [beto]);

      await galeria.quitarmeDeFoto(yo: beto, foto: r.foto);

      expect(await galeria.streamFotosEtiquetado('beto').first, isEmpty);
      final deAna = await galeria.streamMisFotos('ana').first;
      expect(deAna.single.esPrivada, isTrue);
    });

    test('se puede etiquetar después en una foto ya subida', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await conceder('beto', [TipoConsentimiento.etiquetado]);
      await hacerAmigos(ana, beto);
      final r = await galeria.subirFoto(autor: ana, url: urlFoto);

      final despues = await galeria.etiquetar(autor: ana, foto: r.foto, amigos: [beto]);

      expect(despues.foto.etiquetadosIds, ['beto']);
      expect((await galeria.streamFotosEtiquetado('beto').first).length, 1);
    });
  });

  group('HU 41 - Borrar', () {
    test('solo quien la subió puede borrarla', () async {
      await conceder('ana', [TipoConsentimiento.subirImagenes]);
      await conceder('beto', [TipoConsentimiento.etiquetado]);
      await hacerAmigos(ana, beto);
      final r = await galeria.subirFoto(autor: ana, url: urlFoto, etiquetar: [beto]);

      await expectLater(
        galeria.borrarFoto(yo: beto, foto: r.foto),
        throwsA(isA<GaleriaException>()),
      );
      await galeria.borrarFoto(yo: ana, foto: r.foto);

      expect(await galeria.streamMisFotos('ana').first, isEmpty);
      expect(await galeria.streamFotosEtiquetado('beto').first, isEmpty);
    });
  });
}
