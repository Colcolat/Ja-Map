import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/theme/jamap_tokens.dart';
import '../../../core/widgets/server_unavailable_view.dart';
import '../../../core/widgets/water_lottie_indicator.dart';
import '../../incidencias/models/incidencia_resumen.dart';
import '../../incidencias/screens/incidencia_detalle_screen.dart';
import '../../incidencias/services/incidencia_api_service.dart';

/// Pestaña 2 (Mapa — Ja'Map): Mapa interactivo real de Merida usando
/// OpenStreetMap oficial (sin API Key) con filtro nocturno teal en Dark Mode
/// y tiles nativos en Light Mode, circulos reales de 50m y pines interactivos.
class MapaMeridaTab extends StatefulWidget {
  final Future<List<IncidenciaResumen>> incidenciasFuture;
  final IncidenciaApiService apiService;
  final VoidCallback onRefresh;
  final JaMapPalette palette;

  const MapaMeridaTab({
    super.key,
    required this.incidenciasFuture,
    required this.apiService,
    required this.onRefresh,
    this.palette = JaMapPalette.dark,
  });

  @override
  State<MapaMeridaTab> createState() => _MapaMeridaTabState();
}

class _MapaMeridaTabState extends State<MapaMeridaTab> {
  static const LatLng _meridaCenter = LatLng(20.9850, -89.6220);

  // Matriz de inversion nocturna teal-oscuro para tiles de OpenStreetMap (0 API Keys)
  static const List<double> _darkPondMapMatrix = [
    -0.82, 0, 0, 0, 210,
    0, -0.78, 0, 0, 224,
    0, 0, -0.75, 0, 224,
    0, 0, 0, 1, 0,
  ];

  static const List<({String? value, String label})> _filtros = [
    (value: null, label: 'Todas'),
    (value: 'FUGA_VIA_PUBLICA', label: 'Vía pública'),
    (value: 'FUGA_TOMA_DOMICILIARIA', label: 'Toma'),
    (value: 'SIN_SERVICIO', label: 'Sin servicio'),
    (value: 'BAJA_PRESION', label: 'Baja presión'),
  ];

  final MapController _mapController = MapController();
  String? _selectedTipo;
  int? _selectedId;

  Color _pinColor(IncidenciaResumen item, JaMapPalette p) {
    if (item.esPrioridadAlta) return p.alertOrange;
    if (item.estado == 'ASIGNADA') return p.koiGold;
    if (item.estado == 'EN_REPARACION') return p.infoBlue;
    if (item.estado == 'CERRADA') return p.closedGreen;
    return p.aquaAccent;
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return FutureBuilder<List<IncidenciaResumen>>(
      future: widget.incidenciasFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: WaterLottieIndicator(label: 'Cargando mapa de Mérida...'),
          );
        }
        if (snapshot.hasError) {
          return ServerUnavailableView(onRetry: widget.onRefresh);
        }

        final all = snapshot.data ?? const [];
        final withCoords = all
            .where((i) => i.latitud != null && i.longitud != null)
            .where((i) => _selectedTipo == null || i.tipo == _selectedTipo)
            .toList();

        IncidenciaResumen? selected;
        if (withCoords.isNotEmpty) {
          selected = withCoords.firstWhere(
            (i) => i.id == _selectedId,
            orElse: () => withCoords.first,
          );
        }

        final tileLayer = TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'jj.jamap.jamap_app',
        );

        return Stack(
          children: [
            FlutterMap(
              mapController: _mapController,
              options: MapOptions(
                initialCenter: selected != null
                    ? LatLng(selected.latitud!, selected.longitud!)
                    : _meridaCenter,
                initialZoom: 12.6,
                minZoom: 10.5,
                maxZoom: 18.0,
                backgroundColor: p.surface,
              ),
              children: [
                if (p.isLight)
                  tileLayer
                else
                  ColorFiltered(
                    colorFilter: const ColorFilter.matrix(_darkPondMapMatrix),
                    child: tileLayer,
                  ),
                // Radios reales de 50m de deduplicacion geoespacial
                CircleLayer(
                  circles: withCoords.map((item) {
                    final color = _pinColor(item, p);
                    final isSel = selected?.id == item.id;
                    return CircleMarker(
                      point: LatLng(item.latitud!, item.longitud!),
                      radius: 50,
                      useRadiusInMeter: true,
                      color: color.withValues(alpha: isSel ? 0.25 : 0.13),
                      borderColor: color.withValues(alpha: isSel ? 0.9 : 0.5),
                      borderStrokeWidth: isSel ? 1.8 : 1.0,
                    );
                  }).toList(),
                ),
                // Pines interactivos con contador de reportes
                MarkerLayer(
                  markers: withCoords.map((item) {
                    final color = _pinColor(item, p);
                    final isSel = selected?.id == item.id;
                    final size = isSel ? 36.0 : 28.0;
                    return Marker(
                      point: LatLng(item.latitud!, item.longitud!),
                      width: size,
                      height: size,
                      child: GestureDetector(
                        onTap: () {
                          setState(() => _selectedId = item.id);
                          _mapController.move(
                            LatLng(item.latitud!, item.longitud!),
                            14.8,
                          );
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 140),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: color,
                            border: Border.all(
                              color: Colors.white,
                              width: isSel ? 2.5 : 1.5,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: color.withValues(alpha: 0.65),
                                blurRadius: isSel ? 12 : 6,
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            '${item.totalReportes}',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: (!p.isLight &&
                                      (color == p.aquaAccent ||
                                          color == p.koiGold))
                                  ? JaMapTokens.surface
                                  : Colors.white,
                              fontSize: isSel ? 12.5 : 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),

            // Chips flotantes de filtro en la parte superior
            Positioned(
              top: 12,
              left: 12,
              right: 12,
              child: SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _filtros.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final f = _filtros[index];
                    final active = _selectedTipo == f.value;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedTipo = f.value),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 13, vertical: 7),
                        decoration: BoxDecoration(
                          color: active
                              ? p.aquaTint
                              : p.surfaceContainer.withValues(alpha: 0.94),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: active ? p.aquaAccent : p.outline,
                          ),
                        ),
                        child: Text(
                          f.label,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            color: active ? p.aquaAccent : p.onSurfaceVariant,
                            fontSize: 12,
                            fontWeight:
                                active ? FontWeight.bold : FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            // Boton flotante para recentrar en Merida
            Positioned(
              right: 14,
              bottom: selected != null ? 168 : 20,
              child: FloatingActionButton.small(
                heroTag: 'recenter_map',
                backgroundColor: p.surfaceContainer.withValues(alpha: 0.95),
                foregroundColor: p.aquaAccent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(color: p.outline),
                ),
                onPressed: () => _mapController.move(_meridaCenter, 12.6),
                child: const Icon(Icons.my_location_rounded, size: 19),
              ),
            ),

            // Tarjeta inferior del pin seleccionado
            if (selected != null)
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: _MapPreviewCard(
                  item: selected,
                  palette: p,
                  onVerDetalle: () async {
                    final changed = await Navigator.push<bool>(
                      context,
                      MaterialPageRoute(
                        builder: (_) => IncidenciaDetalleScreen(
                          incidenciaId: selected!.id,
                          apiService: widget.apiService,
                        ),
                      ),
                    );
                    if (changed == true) widget.onRefresh();
                  },
                ),
              ),
          ],
        );
      },
    );
  }
}

class _MapPreviewCard extends StatelessWidget {
  final IncidenciaResumen item;
  final JaMapPalette palette;
  final VoidCallback onVerDetalle;

  const _MapPreviewCard({
    required this.item,
    required this.palette,
    required this.onVerDetalle,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final badgeColor = item.esPrioridadAlta ? p.alertOrange : p.koiGold;

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: p.surfaceContainer.withValues(alpha: 0.97),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.esPrioridadAlta
              ? p.alertOrange.withValues(alpha: 0.7)
              : p.outline,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isLight ? 0.14 : 0.45),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: item.imageUrl != null && item.imageUrl!.isNotEmpty
                      ? Image.network(
                          item.imageUrl!,
                          fit: BoxFit.cover,
                          cacheWidth: 240,
                          gaplessPlayback: true,
                          errorBuilder: (_, _, _) => Container(
                            color: p.surfaceOverlay,
                            child: Icon(
                              Icons.water_drop_rounded,
                              color: p.aquaAccent,
                            ),
                          ),
                        )
                      : Container(
                          color: p.surfaceOverlay,
                          child: Icon(
                            Icons.water_drop_rounded,
                            color: p.aquaAccent,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: badgeColor,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.esPrioridadAlta
                                ? 'Prioridad alta'
                                : item.estadoLabel,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: item.esPrioridadAlta
                                  ? Colors.white
                                  : JaMapTokens.surface,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'P${item.prioridad} · 50m',
                          style: TextStyle(
                            fontFamily: 'monospace',
                            color: p.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      item.direccionFormateada,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.onSurface,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      item.tipoLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: p.onSurfaceVariant,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Reportes',
                    style: TextStyle(
                      color: p.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                  Text(
                    '${item.totalReportes}',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      color: p.koiGold,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Costo est.',
                    style: TextStyle(
                      color: p.onSurfaceVariant,
                      fontSize: 10,
                    ),
                  ),
                  Text(
                    item.costoFormateado ?? 'N/D',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      color: p.aquaAccent,
                      fontSize: 13.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: p.primary,
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onVerDetalle,
                child: const Text(
                  'Ver detalle',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
