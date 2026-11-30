import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:jamap_app/features/incidencias/models/incidencia_detalle.dart';
import 'package:jamap_app/features/incidencias/models/incidencia_resumen.dart';
import 'package:jamap_app/features/incidencias/screens/incidencia_detalle_screen.dart';
import 'package:jamap_app/features/incidencias/screens/incidencia_form_screen.dart';
import 'package:jamap_app/features/incidencias/screens/incidencias_screen.dart';
import 'package:jamap_app/features/incidencias/services/incidencia_api_service.dart';

class _CrudFakeApiService extends IncidenciaApiService {
  final List<IncidenciaDetalle> store;
  int? lastDeletedId;
  int? lastUpdatedId;
  String? lastCreatedCalle;

  _CrudFakeApiService(this.store);

  @override
  Future<List<IncidenciaResumen>> fetchIncidencias({
    String? tipo,
    String? estado,
    String? q,
    int page = 0,
    int size = 25,
  }) async {
    return store.map((e) => e.toResumen()).toList();
  }

  @override
  Future<IncidenciaDetalle> fetchDetalle(int id) async {
    return store.firstWhere((e) => e.id == id);
  }

  @override
  Future<CrearReporteResultado> crearReporte({
    required String tipo,
    required double latitud,
    required double longitud,
    String? fotoUrl,
    String? comentario,
    String? direccionCapturada,
    String? calle,
    String? numero,
    String? cruzamiento1,
    String? cruzamiento2,
    String? colonia,
    String? userUid,
  }) async {
    lastCreatedCalle = calle;
    final created = IncidenciaDetalle(
      id: 99,
      tipo: tipo,
      estado: 'ABIERTA',
      latitud: latitud,
      longitud: longitud,
      calle: calle,
      numero: numero,
      colonia: colonia,
      prioridad: 10,
      imageUrl: fotoUrl,
      totalReportes: 1,
      reportes: [
        ReporteItem(
          id: 500,
          comentario: comentario,
          direccionCapturada: direccionCapturada,
          origen: 'APP',
        ),
      ],
    );
    store.add(created);
    return CrearReporteResultado(
      resultado: 'NUEVO',
      incidencia: created.toResumen(),
    );
  }

  @override
  Future<IncidenciaDetalle> actualizarIncidencia({
    required int id,
    required String tipo,
    required String estado,
    double? latitud,
    double? longitud,
    String? calle,
    String? numero,
    String? cruzamiento1,
    String? cruzamiento2,
    String? colonia,
    int? prioridad,
    double? costoEstimado,
    String? asignadoA,
    String? fotoEvidenciaUrl,
    String? imageUrl,
  }) async {
    lastUpdatedId = id;
    final idx = store.indexWhere((e) => e.id == id);
    final updated = IncidenciaDetalle(
      id: id,
      tipo: tipo,
      estado: estado,
      latitud: latitud,
      longitud: longitud,
      calle: calle,
      numero: numero,
      colonia: colonia,
      prioridad: prioridad ?? 10,
      costoEstimado: costoEstimado,
      imageUrl: imageUrl,
      totalReportes: store[idx].totalReportes,
      reportes: store[idx].reportes,
    );
    store[idx] = updated;
    return updated;
  }

  @override
  Future<void> eliminarIncidencia(int id) async {
    lastDeletedId = id;
    store.removeWhere((e) => e.id == id);
  }
}

void main() {
  IncidenciaDetalle sampleDetalle() => const IncidenciaDetalle(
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
        totalReportes: 1,
        reportes: [
          ReporteItem(
            id: 10,
            comentario: 'Fuga fuerte en pavimento',
            direccionCapturada: 'Calle 60 #485, Centro',
            origen: 'APP',
          ),
        ],
      );

  testWidgets('CRUD: crear reporte desde FAB en IncidenciasScreen llama POST y recarga lista', (tester) async {
    final api = _CrudFakeApiService([sampleDetalle()]);

    await tester.pumpWidget(MaterialApp(home: IncidenciasScreen(apiService: api)));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Nuevo reporte'));
    await tester.pumpAndSettle();
    expect(find.byType(IncidenciaFormScreen), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextFormField, 'Calle'), 'Calle 21');
    await tester.enterText(find.widgetWithText(TextFormField, 'Colonia'), 'Garcia Gineres');

    await tester.ensureVisible(find.text('Crear reporte'));
    await tester.tap(find.text('Crear reporte'));
    await tester.pumpAndSettle();

    expect(api.lastCreatedCalle, 'Calle 21');
    expect(find.textContaining('Calle 21'), findsOneWidget);
  });

  testWidgets('CRUD: abrir detalle, editar (PUT) y eliminar (DELETE) con confirmacion', (tester) async {
    final api = _CrudFakeApiService([sampleDetalle()]);

    await tester.pumpWidget(MaterialApp(home: IncidenciasScreen(apiService: api)));
    await tester.pumpAndSettle();

    // Abrir detalle tocando la tarjeta
    await tester.tap(find.text('Fuga en vía pública'));
    await tester.pumpAndSettle();
    expect(find.byType(IncidenciaDetalleScreen), findsOneWidget);
    expect(find.text('Fuga fuerte en pavimento'), findsOneWidget);

    // Editar (PUT)
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextFormField, 'Colonia'), 'Mejorada');
    await tester.ensureVisible(find.text('Guardar cambios'));
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    expect(api.lastUpdatedId, 1);
    expect(find.textContaining('Mejorada'), findsOneWidget);

    // Eliminar (DELETE)
    await tester.tap(find.byTooltip('Eliminar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();

    expect(api.lastDeletedId, 1);
    expect(find.byType(IncidenciasScreen), findsOneWidget);
    expect(find.text('Fuga en vía pública'), findsNothing);
  });
}
