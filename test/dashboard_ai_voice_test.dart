import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jamap_app/features/chat/screens/ai_chat_tab.dart';
import 'package:jamap_app/features/chat/services/chat_api_service.dart';
import 'package:jamap_app/features/dashboard/screens/dashboard_tab.dart';
import 'package:jamap_app/features/home/screens/home_shell_screen.dart';
import 'package:jamap_app/features/incidencias/models/incidencia_resumen.dart';
import 'package:jamap_app/features/incidencias/screens/incidencias_screen.dart';
import 'package:jamap_app/features/incidencias/services/incidencia_api_service.dart';

class _StubIncidenciaApi extends IncidenciaApiService {
  final List<IncidenciaResumen> items;

  _StubIncidenciaApi(this.items);

  @override
  Future<List<IncidenciaResumen>> fetchIncidencias({
    String? tipo,
    String? estado,
    String? q,
    int page = 0,
    int size = 20,
  }) async =>
      items;
}

class _StubChatApi extends ChatApiService {
  String? lastQuestion;

  @override
  Future<ChatApiReply> sendMessage({
    required String message,
    List<ChatTurn> history = const [],
  }) async {
    lastQuestion = message;
    return const ChatApiReply(
      reply: 'La fuga más urgente es #1 en Calle 60, Centro (P66).',
      degraded: false,
      model: 'gemini-3.5-flash-lite',
      incidenciasAnalizadas: 16,
    );
  }
}

void main() {
  final sample = [
    const IncidenciaResumen(
      id: 1,
      tipo: 'FUGA_VIA_PUBLICA',
      estado: 'ABIERTA',
      latitud: 20.96745,
      longitud: -89.62371,
      calle: 'Calle 60',
      numero: '485',
      colonia: 'Centro',
      prioridad: 66,
      costoEstimado: 4200,
      totalReportes: 5,
    ),
    const IncidenciaResumen(
      id: 2,
      tipo: 'BAJA_PRESION',
      estado: 'CERRADA',
      latitud: 21.0181,
      longitud: -89.5844,
      calle: 'Calle 7',
      numero: '210',
      colonia: 'Altabrisa',
      prioridad: 32,
      costoEstimado: 1900,
      totalReportes: 3,
    ),
  ];

  testWidgets('DashboardTab muestra KPIs, distribución por tipo y colonias críticas',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DashboardTab(
            incidenciasFuture: Future.value(sample),
            apiService: _StubIncidenciaApi(sample),
            onRefresh: () {},
            onVerTodas: () {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Ja’Map · Mérida'), findsOneWidget);
    expect(find.text('AWS En vivo'), findsOneWidget);
    expect(find.text('Distribución por tipo'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('P66'), 200);
    expect(find.text('Colonias críticas'), findsOneWidget);
    expect(find.text('P66'), findsOneWidget);
  });

  testWidgets('AiChatTab envia pregunta rapida y renderiza respuesta de Gemini',
      (tester) async {
    final chatStub = _StubChatApi();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AiChatTab(chatApiService: chatStub),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('¿Cuál es la más urgente?'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(chatStub.lastQuestion, '¿Cuál es la más urgente?');
    expect(
      find.text('La fuga más urgente es #1 en Calle 60, Centro (P66).'),
      findsOneWidget,
    );
  });

  testWidgets('IncidenciasScreen incluye boton de busqueda por voz',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: IncidenciasScreen(apiService: _StubIncidenciaApi(sample)),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.byTooltip('Búsqueda por voz'), findsOneWidget);
  });

  testWidgets('HomeShellScreen muestra las 4 pestañas Panel, Mapa, Reportes e IA',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: HomeShellScreen(
          apiService: _StubIncidenciaApi(sample),
          chatApiService: _StubChatApi(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    final nav = find.byType(BottomNavigationBar);
    expect(find.descendant(of: nav, matching: find.text('Panel')), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.text('Mapa')), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.text('Reportes')), findsOneWidget);
    expect(find.descendant(of: nav, matching: find.text('IA')), findsOneWidget);
  });
}
