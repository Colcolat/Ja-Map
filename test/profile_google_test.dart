import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jamap_app/core/config/api_config.dart';
import 'package:jamap_app/features/auth/screens/login_screen.dart';
import 'package:jamap_app/features/incidencias/models/incidencia_resumen.dart';
import 'package:jamap_app/features/incidencias/screens/incidencias_screen.dart';
import 'package:jamap_app/features/incidencias/services/incidencia_api_service.dart';
import 'package:jamap_app/features/perfil/screens/settings_screen.dart';

class _EmptyApiService extends IncidenciaApiService {
  @override
  Future<List<IncidenciaResumen>> fetchIncidencias({
    String? tipo,
    String? estado,
    String? q,
    int page = 0,
    int size = 20,
  }) async =>
      const [];
}

void main() {
  tearDown(() {
    ApiConfig.setOverrideBaseUrl(null);
  });

  testWidgets('SettingsScreen muestra el Gafete de Perfil completo',
      (tester) async {
    final profile = UserProfileData(
      displayName: 'Juan Jose',
      email: 'juan.jose@gmail.com',
      uid: 'uid-merida-9988',
      creationTime: DateTime(2026, 11, 25, 14, 30),
      providerIds: const ['google.com'],
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(profileOverride: profile),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+==[ GAFETE DE PERFIL ]==+'), findsOneWidget);
    expect(find.text('Juan Jose'), findsOneWidget);
    expect(find.text('Google'), findsOneWidget);
    expect(find.text('juan.jose@gmail.com'), findsOneWidget);
    expect(find.text('uid-merida-9988'), findsOneWidget);
    expect(find.text('25/11/2026 · 14:30'), findsOneWidget);
  });

  testWidgets('SettingsScreen actualiza y restablece la URL del servidor API',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: SettingsScreen(
          profileOverride: UserProfileData(
            email: 'demo@jamap.mx',
            uid: 'uid-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final field = find.byType(TextField);
    await tester.enterText(field, 'http://54.12.34.56:8090/api/');
    await tester.tap(find.text('Guardar URL'));
    await tester.pump();

    expect(ApiConfig.baseUrl, 'http://54.12.34.56:8090/api');

    await tester.tap(find.text('Restablecer'));
    await tester.pump();
    expect(ApiConfig.baseUrl, 'http://localhost:8090/api');
  });

  testWidgets('SettingsScreen ejecuta onSignOut y regresa a LoginScreen',
      (tester) async {
    bool signedOut = false;

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          profileOverride: const UserProfileData(
            email: 'demo@jamap.mx',
            uid: 'uid-2',
          ),
          onSignOut: () async {
            signedOut = true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Cerrar sesión'));
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(signedOut, isTrue);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets(
      'LoginScreen: Continuar con Google dispara salto del Koi y navega con pushReplacement',
      (tester) async {
    bool googleCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          successDelay: const Duration(milliseconds: 50),
          onGoogleSignIn: () async {
            googleCalled = true;
          },
          homeBuilder: (_) => const Scaffold(body: Text('HOME_GOOGLE_OK')),
        ),
      ),
    );

    // Esperar animacion de ola de entrada
    await tester.pump(const Duration(milliseconds: 1600));

    final googleBtn = find.text('Continuar con Google');
    expect(googleBtn, findsOneWidget);
    await tester.ensureVisible(googleBtn);
    await tester.tap(googleBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(googleCalled, isTrue);
    expect(find.text('HOME_GOOGLE_OK'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });

  testWidgets('LoginScreen: error en Google Sign-In muestra SnackBar',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          onGoogleSignIn: () async => throw Exception('google-error'),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 1600));
    final googleBtn = find.text('Continuar con Google');
    await tester.ensureVisible(googleBtn);
    await tester.tap(googleBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('No se pudo iniciar sesión con Google'), findsOneWidget);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('IncidenciasScreen incluye acceso a Configuración en AppBar',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: IncidenciasScreen(apiService: _EmptyApiService()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Configuración'), findsOneWidget);
  });

  testWidgets(
      'LoginScreen: Continuar con Microsoft dispara salto del Koi y navega con pushReplacement',
      (tester) async {
    bool microsoftCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: LoginScreen(
          successDelay: const Duration(milliseconds: 50),
          onMicrosoftSignIn: () async {
            microsoftCalled = true;
          },
          homeBuilder: (_) => const Scaffold(body: Text('HOME_MICROSOFT_OK')),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 1600));

    final msBtn = find.text('Continuar con Microsoft');
    expect(msBtn, findsOneWidget);
    await tester.ensureVisible(msBtn);
    await tester.tap(msBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();

    expect(microsoftCalled, isTrue);
    expect(find.text('HOME_MICROSOFT_OK'), findsOneWidget);
    expect(find.byType(LoginScreen), findsNothing);
  });
}
