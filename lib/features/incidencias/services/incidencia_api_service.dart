import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';
import '../models/incidencia_detalle.dart';
import '../models/incidencia_resumen.dart';

/// Cliente HTTP completo (GET, POST, PUT, DELETE) conectado al backend Spring Boot.
class IncidenciaApiService {
  final http.Client _client;

  IncidenciaApiService({http.Client? client})
      : _client = client ?? http.Client();

  Future<List<IncidenciaResumen>> fetchIncidencias({
    String? tipo,
    String? estado,
    String? q,
    int page = 0,
    int size = 25,
  }) async {
    final queryParams = <String, String>{
      'page': page.toString(),
      'size': size.toString(),
    };
    if (tipo != null && tipo.isNotEmpty) queryParams['tipo'] = tipo;
    if (estado != null && estado.isNotEmpty) queryParams['estado'] = estado;
    if (q != null && q.trim().isNotEmpty) queryParams['q'] = q.trim();

    final uri = Uri.parse('${ApiConfig.baseUrl}/incidencias')
        .replace(queryParameters: queryParams);

    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception(
        'Error HTTP ${response.statusCode} al consultar incidencias.',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes));
    final List<dynamic> items = decoded is Map<String, dynamic>
        ? (decoded['content'] as List<dynamic>? ?? const [])
        : (decoded as List<dynamic>);

    return items
        .whereType<Map<String, dynamic>>()
        .map(IncidenciaResumen.fromJson)
        .toList();
  }

  Future<IncidenciaDetalle> fetchDetalle(int id) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/incidencias/$id');
    final response = await _client
        .get(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception(
        'Error HTTP ${response.statusCode} al consultar la incidencia #$id.',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return IncidenciaDetalle.fromJson(decoded);
  }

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
    final uri = Uri.parse('${ApiConfig.baseUrl}/reportes');
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
      if (userUid != null && userUid.isNotEmpty) 'X-User-Uid': userUid,
    };

    final body = jsonEncode({
      'tipo': tipo,
      'latitud': latitud,
      'longitud': longitud,
      'fotoUrl': _nullIfBlank(fotoUrl),
      'comentario': _nullIfBlank(comentario),
      'direccionCapturada': _nullIfBlank(direccionCapturada),
      'calle': _nullIfBlank(calle),
      'numero': _nullIfBlank(numero),
      'cruzamiento1': _nullIfBlank(cruzamiento1),
      'cruzamiento2': _nullIfBlank(cruzamiento2),
      'colonia': _nullIfBlank(colonia),
    });

    final response = await _client
        .post(uri, headers: headers, body: body)
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 201 && response.statusCode != 200) {
      throw Exception(
        'Error HTTP ${response.statusCode} al crear reporte.',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return CrearReporteResultado.fromJson(decoded);
  }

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
    final uri = Uri.parse('${ApiConfig.baseUrl}/incidencias/$id');
    final body = jsonEncode({
      'tipo': tipo,
      'estado': estado,
      'latitud': latitud,
      'longitud': longitud,
      'calle': _nullIfBlank(calle),
      'numero': _nullIfBlank(numero),
      'cruzamiento1': _nullIfBlank(cruzamiento1),
      'cruzamiento2': _nullIfBlank(cruzamiento2),
      'colonia': _nullIfBlank(colonia),
      'prioridad': prioridad,
      'costoEstimado': costoEstimado,
      'asignadoA': _nullIfBlank(asignadoA),
      'fotoEvidenciaUrl': _nullIfBlank(fotoEvidenciaUrl),
      'imageUrl': _nullIfBlank(imageUrl),
    });

    final response = await _client
        .put(
          uri,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: body,
        )
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 200) {
      throw Exception(
        'Error HTTP ${response.statusCode} al actualizar la incidencia #$id.',
      );
    }

    final decoded = jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return IncidenciaDetalle.fromJson(decoded);
  }

  Future<void> eliminarIncidencia(int id) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/incidencias/$id');
    final response = await _client
        .delete(uri, headers: const {'Accept': 'application/json'})
        .timeout(const Duration(seconds: 10));

    if (response.statusCode != 204 && response.statusCode != 200) {
      throw Exception(
        'Error HTTP ${response.statusCode} al eliminar la incidencia #$id.',
      );
    }
  }

  String? _nullIfBlank(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return value.trim();
  }
}
