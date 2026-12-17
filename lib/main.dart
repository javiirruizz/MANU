import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import 'core/app_theme.dart';
import 'core/tamanos.dart';
import 'data/auth_repository.dart';
import 'firebase_options.dart';
import 'viewmodels/auth_view_model.dart';
import 'viewmodels/motricidad_view_model.dart';
import 'viewmodels/theme_view_model.dart';
import 'data/usuario_repository.dart';
import 'views/widgets/barrido_conmutador.dart';
import 'views/admin_home_page.dart';
import 'views/agenda_page.dart';
import 'views/cambiar_password_page.dart';
import 'views/familiar/familiar_home_page.dart';
import 'views/login_page.dart';
import 'models/usuario.dart';

/// Se guarda para que la semántica siga activa mientras dure la app.
// ignore: unused_element
SemanticsHandle? _semantica;

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // En la web, Flutter dibuja la pantalla como una imagen: sin esto, los
  // lectores de pantalla y los validadores de accesibilidad no ven nada
  if (kIsWeb) _semantica = SemanticsBinding.instance.ensureSemantics();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.landscapeLeft,
    DeviceOrientation.landscapeRight,
  ]);

  runApp(const MiAgendaApp());
}

class MiAgendaApp extends StatelessWidget {
  const MiAgendaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(AuthRepository()),
        ), //[cite: 13]
        ChangeNotifierProvider(
          create: (_) => ThemeViewModel(),
        ), // Inyectamos el gestor de temas
        // Ajustes de movimiento del alumno con sesión iniciada (HU 24.2)
        ChangeNotifierProxyProvider<AuthViewModel, MotricidadViewModel>(
          create: (_) => MotricidadViewModel(UsuarioRepository()),
          update: (_, auth, vm) => vm!..seguirA(auth.usuario),
        ),
      ],
      // Usamos Consumer para que MaterialApp escuche los cambios y se redibuje al instante
      child: Consumer<ThemeViewModel>(
        builder: (context, themeVM, child) {
          return MaterialApp(
            title: 'Mi Agenda',
            // En español: el lector de pantalla y los calendarios lo usan,
            // y en la web se declara como idioma de la página
            locale: const Locale('es', 'ES'),
            supportedLocales: const [Locale('es', 'ES')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            debugShowCheckedModeBanner: false, //[cite: 13]
            // Conectamos el constructor dinámico en lugar de AppTheme.light
            theme: AppTheme.build(
              tema: themeVM.temaActual,
              altoContraste: themeVM.altoContraste,
              familiaLetra: themeVM.letra.tipo.familia,
            ),
            home: const AuthGate(), //[cite: 13]
            // Barrido con pulsador por encima de todas las pantallas, y el
            // tamaño de letra elegido en Preferencias para todos los textos
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                // Se suma al tamaño que ya pida el sistema
                textScaler: TextScaler.linear(
                  MediaQuery.textScalerOf(context).scale(1) *
                      themeVM.letra.tamano.factor,
                ),
              ),
              child: SoloPictogramasScope(
                activo: themeVM.letra.soloPictogramas,
                child: BarridoConmutador(
                  ajustes: context.watch<MotricidadViewModel>().ajustes,
                  child: child!,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Decide qué pantalla mostrar según el estado de la sesión.
class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthViewModel>();

    if (auth.inicializando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final usuario = auth.usuario;

    // Cada usuario ve los colores que eligió en "Mi espacio"
    final tema = context.read<ThemeViewModel>();
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => tema.usarPreferenciasDe(usuario),
    );

    if (usuario == null) return const LoginPage();
    if (usuario.debeCambiarPassword) return const CambiarPasswordPage();
    if (usuario.esAdministrador || usuario.rol == RolUsuario.profesor) {
      return const AdminHomePage();
    }
    if (usuario.rol == RolUsuario.familiar) {
      return const FamiliarHomePage();
    }
    return AgendaPage();
  }
}
