import '../../../core/config/api_config.dart';
import 'incidencia_resumen.dart';

/// Modelo de un reporte individual devuelto dentro de `GET /api/incidencias/{id}`.
class ReporteItem {
  final int id;
  final String? uidCiudadano;
  final String? fotoUrl;
  final String? comentario;
  final String? direccionCapturada;
  final double? latitud;
  final double? longitud;
  final String origen;
  final DateTime? fechaReporte;

  const ReporteItem({
    required this.id,
    this.uidCiudadano,
    this.fotoUrl,
    this.comentario,
    this.direccionCapturada,
    this.latitud,
    this.longitud,
    required this.origen,
    this.fechaReporte,
  });

  factory ReporteItem.fromJson(Map<String, dynamic> json) {
    return ReporteItem(
      id: (json['id'] as num).toInt(),
      uidCiudadano: json['uidCiudadano'] as String?,
      fotoUrl: ApiConfig.normalizeImageUrl(json['fotoUrl'] as String?),
      comentario: json['comentario'] as String?,
      direccionCapturada: json['direccionCapturada'] as String?,
      latitud: (json['latitud'] as num?)?.toDouble(),
      longitud: (json['longitud'] as num?)?.toDouble(),
      origen: (json['origen'] ?? 'APP').toString(),
      fechaReporte: json['fechaReporte'] != null
          ? DateTime.tryParse(json['fechaReporte'].toString())
          : null,
    );
  }
}

/// Modelo completo de una incidencia devuelto por `GET /api/incidencias/{id}` y `PUT /api/incidencias/{id}`.
class IncidenciaDetalle {
  final int id;
  final String tipo;
  final String estado;
  final double? latitud;
  final double? longitud;
  final String? calle;
  final String? numero;
  final String? cruzamiento1;
  final String? cruzamiento2;
  final String? colonia;
  final int prioridad;
  final double? costoEstimado;
  final String? asignadoA;
  final String? imageUrl;
  final String? fotoEvidenciaUrl;
  final DateTime? fechaApertura;
  final DateTime? fechaCierre;
  final int totalReportes;
  final List<ReporteItem> reportes;

  const IncidenciaDetalle({
    required this.id,
    required this.tipo,
    required this.estado,
    this.latitud,
    this.longitud,
    this.calle,
    this.numero,
    this.cruzamiento1,
    this.cruzamiento2,
    this.colonia,
    required this.prioridad,
    this.costoEstimado,
    this.asignadoA,
    this.imageUrl,
    this.fotoEvidenciaUrl,
    this.fechaApertura,
    this.fechaCierre,
    required this.totalReportes,
    required this.reportes,
  });

  factory IncidenciaDetalle.fromJson(Map<String, dynamic> json) {
    final rawReportes = json['reportes'] as List<dynamic>? ?? const [];
    final reportes = rawReportes
        .whereType<Map<String, dynamic>>()
        .map(ReporteItem.fromJson)
        .toList();

    final resolvedImage = ApiConfig.normalizeImageUrl(
      (json['imageUrl'] as String?) ??
          (json['fotoEvidenciaUrl'] as String?) ??
          reportes
              .map((r) => r.fotoUrl)
              .where((u) => u != null && u.trim().isNotEmpty)
              .firstOrNull,
    );

    return IncidenciaDetalle(
      id: (json['id'] as num).toInt(),
      tipo: (json['tipo'] ?? 'FUGA_VIA_PUBLICA').toString(),
      estado: (json['estado'] ?? 'ABIERTA').toString(),
      latitud: (json['latitud'] as num?)?.toDouble(),
      longitud: (json['longitud'] as num?)?.toDouble(),
      calle: json['calle'] as String?,
      numero: json['numero'] as String?,
      cruzamiento1: json['cruzamiento1'] as String?,
      cruzamiento2: json['cruzamiento2'] as String?,
      colonia: json['colonia'] as String?,
      prioridad: (json['prioridad'] as num?)?.toInt() ?? 0,
      costoEstimado: (json['costoEstimado'] as num?)?.toDouble(),
      asignadoA: json['asignadoA'] as String?,
      imageUrl: resolvedImage,
      fotoEvidenciaUrl:
          ApiConfig.normalizeImageUrl(json['fotoEvidenciaUrl'] as String?),
      fechaApertura: json['fechaApertura'] != null
          ? DateTime.tryParse(json['fechaApertura'].toString())
          : null,
      fechaCierre: json['fechaCierre'] != null
          ? DateTime.tryParse(json['fechaCierre'].toString())
          : null,
      totalReportes: (json['totalReportes'] as num?)?.toInt() ?? reportes.length,
      reportes: reportes,
    );
  }

  IncidenciaResumen toResumen() => IncidenciaResumen(
        id: id,
        tipo: tipo,
        estado: estado,
        latitud: latitud,
        longitud: longitud,
        calle: calle,
        numero: numero,
        cruzamiento1: cruzamiento1,
        cruzamiento2: cruzamiento2,
        colonia: colonia,
        prioridad: prioridad,
        costoEstimado: costoEstimado,
        asignadoA: asignadoA,
        imageUrl: imageUrl,
        fotoPrincipalUrl: imageUrl,
        totalReportes: totalReportes,
        fechaApertura: fechaApertura,
        fechaCierre: fechaCierre,
      );

  String get tipoLabel => toResumen().tipoLabel;
  String get estadoLabel => toResumen().estadoLabel;
  String get direccionFormateada => toResumen().direccionFormateada;
  String? get costoFormateado => toResumen().costoFormateado;
  bool get esPrioridadAlta => prioridad >= 50;
}

/// Respuesta de `POST /api/reportes` indicando si fue NUEVO o VINCULADO por deduplicacion.
class CrearReporteResultado {
  final String resultado;
  final double? distanciaMetros;
  final IncidenciaResumen incidencia;

  const CrearReporteResultado({
    required this.resultado,
    this.distanciaMetros,
    required this.incidencia,
  });

  factory CrearReporteResultado.fromJson(Map<String, dynamic> json) {
    return CrearReporteResultado(
      resultado: (json['resultado'] ?? 'NUEVO').toString(),
      distanciaMetros: (json['distanciaMetros'] as num?)?.toDouble(),
      incidencia: IncidenciaResumen.fromJson(
        json['incidencia'] as Map<String, dynamic>,
      ),
    );
  }

  bool get fueVinculado => resultado == 'VINCULADO';
}
