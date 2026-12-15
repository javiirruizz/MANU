import 'package:flutter_test/flutter_test.dart';
import 'package:manu/core/app_theme.dart';
import 'package:manu/data/auth_repository.dart';
import 'package:manu/data/chat_repository.dart';
import 'package:manu/models/chat.dart';
import 'package:manu/models/usuario.dart';
import 'package:manu/viewmodels/auth_view_model.dart';
import 'package:manu/views/chat/chat_page.dart';
import 'package:manu/views/familiar/conversaciones_page.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class _FakeAuthRepository extends AuthRepository {
  _FakeAuthRepository(this.sesion);
  final Usuario sesion;

  @override
  Future<Usuario?> restaurarSesion() async => sesion;
}

void main() {
  const profe = Usuario(
    id: 'prof_1',
    nombreUsuario: 'profe.chat',
    nombre: 'Carlos Tutor',
    rol: RolUsuario.profesor,
  );

  const familiar = Usuario(
    id: 'fam_1',
    nombreUsuario: 'ana.chat',
    nombre: 'Ana Familiar',
    rol: RolUsuario.familiar,
  );

  const alumno = Usuario(
    id: 'alum_1',
    nombreUsuario: 'pablo.chat',
    nombre: 'Pablo Alumno',
    rol: RolUsuario.alumno,
  );

  group('HU 32 - Modelos de chat y ChatRepository offline', () {
    test('Conversacion, MensajeChat y formatoHoraChat resuelven participantes',
        () {
      expect(Conversacion.idPara('prof_1', 'fam_1'), 'prof_1_fam_1');

      final conv = Conversacion.fromMap('prof_1_fam_1', {
        'tutorId': 'prof_1',
        'tutorNombre': 'Carlos Tutor',
        'familiarId': 'fam_1',
        'familiarNombre': 'Ana Familiar',
        'ultimoMensaje': 'Hola, todo bien',
        'ultimoAutorId': 'prof_1',
        'noLeidos': {'fam_1': 2, 'prof_1': 0},
      });

      expect(conv.otroId('prof_1'), 'fam_1');
      expect(conv.otroNombre('prof_1'), 'Ana Familiar');
      expect(conv.otroId('fam_1'), 'prof_1');
      expect(conv.otroNombre('fam_1'), 'Carlos Tutor');
      expect(conv.noLeidosDe('fam_1'), 2);
      expect(conv.noLeidosDe('prof_1'), 0);

      final msg = MensajeChat.fromMap('m1', {
        'autorId': 'fam_1',
        'texto': 'Gracias por avisar',
      });
      expect(msg.autorId, 'fam_1');
      expect(msg.texto, 'Gracias por avisar');

      final hoy = DateTime.now();
      final horaHoy = formatoHoraChat(DateTime(hoy.year, hoy.month, hoy.day, 9, 5));
      expect(horaHoy, '09:05');

      final otroDia = formatoHoraChat(DateTime(2025, 3, 4, 14, 7));
      expect(otroDia, '4/3 14:07');
    });

    test('ChatRepository offline devuelve streams vacíos y abre canal seguro',
        () async {
      final repo = ChatRepository();
      expect(await repo.streamConversaciones('prof_1').first, isEmpty);
      expect(await repo.streamNoLeidos('prof_1').first, 0);
      expect(await repo.streamMensajes('prof_1_fam_1').first, isEmpty);

      final conv = await repo.abrirConversacion(tutor: profe, familiar: familiar);
      expect(conv.id, 'prof_1_fam_1');
      expect(conv.tutorNombre, 'Carlos Tutor');
      expect(conv.familiarNombre, 'Ana Familiar');
    });
  });

  group('HU 32 - Control de rol en ConversacionesPage y ChatPage', () {
    testWidgets('bloquea el acceso de alumnos a los mensajes', (tester) async {
      final auth = AuthViewModel(_FakeAuthRepository(alumno));
      await tester.pumpWidget(
        ChangeNotifierProvider<AuthViewModel>.value(
          value: auth,
          child: MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: const ConversacionesPage(),
          ),
        ),
      );
      await tester.pump();

      expect(
        find.text('Los mensajes están disponibles para profesorado y familias.'),
        findsOneWidget,
      );
      expect(find.byType(FloatingActionButton), findsNothing);
    });

    testWidgets(
      'muestra botón adaptado según si entra un familiar o un profesor',
      (tester) async {
        final authFamiliar = AuthViewModel(_FakeAuthRepository(familiar));
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: authFamiliar,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const ConversacionesPage(),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Escribir al tutor'), findsOneWidget);
        expect(find.text('Todavía no hay mensajes'), findsOneWidget);

        final authProfe = AuthViewModel(_FakeAuthRepository(profe));
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          ChangeNotifierProvider<AuthViewModel>.value(
            value: authProfe,
            child: MaterialApp(
              theme: AppTheme.build(tema: TemaColor.azul),
              home: const ConversacionesPage(),
            ),
          ),
        );
        await tester.pump();
        expect(find.text('Escribir a una familia'), findsOneWidget);
      },
    );

    testWidgets(
      'ChatPage muestra estado vacío y habilita Enviar solo con texto',
      (tester) async {
        const conv = Conversacion(
          id: 'prof_1_fam_1',
          tutorId: 'prof_1',
          tutorNombre: 'Carlos Tutor',
          familiarId: 'fam_1',
          familiarNombre: 'Ana Familiar',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.build(tema: TemaColor.azul),
            home: const ChatPage(conversacion: conv, yo: familiar),
          ),
        );
        await tester.pump();

        expect(find.text('Carlos Tutor'), findsOneWidget);
        expect(find.text('Tutor/a'), findsOneWidget);
        expect(
          find.text('Escribe el primer mensaje a Carlos Tutor.'),
          findsOneWidget,
        );

        var enviar = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Enviar'),
        );
        expect(enviar.onPressed, isNull);

        await tester.enterText(find.byType(TextField), 'Hola profe');
        await tester.pump();

        enviar = tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Enviar'),
        );
        expect(enviar.onPressed, isNotNull);
      },
    );
  });
}
