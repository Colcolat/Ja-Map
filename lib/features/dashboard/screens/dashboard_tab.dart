import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/theme/jamap_tokens.dart';
import '../../../core/widgets/server_unavailable_view.dart';
import '../../../core/widgets/water_lottie_indicator.dart';
import '../../incidencias/models/incidencia_resumen.dart';
import '../../incidencias/screens/incidencia_detalle_screen.dart';
import '../../incidencias/services/incidencia_api_service.dart';

/// Pestaña 1 (Panel — Ja'Map): Dashboard ejecutivo fiel al diseño de Google Stitch
/// con KPIs en vivo desde AWS RDS, grafica Donut + barras por tipo y colonias criticas.
class DashboardTab extends StatelessWidget {
  final Future<List<IncidenciaResumen>> incidenciasFuture;
  final IncidenciaApiService apiService;
  final VoidCallback onRefresh;
  final VoidCallback onVerTodas;
  final JaMapPalette palette;

  const DashboardTab({
    super.key,
    required this.incidenciasFuture,
    required this.apiService,
    required this.onRefresh,
    required this.onVerTodas,
    this.palette = JaMapPalette.dark,
  });

  String _formatCostCompact(double total) {
    if (total >= 1000) {
      return '\$${(total / 1000).toStringAsFixed(1)}k';
    }
    return '\$${total.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<IncidenciaResumen>>(
      future: incidenciasFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: WaterLottieIndicator(
              label: 'Sincronizando telemetría de Mérida...',
            ),
          );
        }
        if (snapshot.hasError) {
          return ServerUnavailableView(onRetry: onRefresh);
        }

        final list = snapshot.data ?? const [];
        final total = list.length;
        final activas = list.where((i) => i.estado != 'CERRADA').length;
        final prioridadAlta = list.where((i) => i.esPrioridadAlta).length;
        final totalReportes =
            list.fold<int>(0, (sum, i) => sum + i.totalReportes);
        final costoTotal = list.fold<double>(
            0.0, (sum, i) => sum + (i.costoEstimado ?? 0.0));

        final cVia =
            list.where((i) => i.tipo == 'FUGA_VIA_PUBLICA').length;
        final cToma =
            list.where((i) => i.tipo == 'FUGA_TOMA_DOMICILIARIA').length;
        final cSin = list.where((i) => i.tipo == 'SIN_SERVICIO').length;
        final cBaja = list.where((i) => i.tipo == 'BAJA_PRESION').length;

        final criticas = [...list]
          ..sort((a, b) => b.prioridad.compareTo(a.prioridad));
        final topCriticas = criticas.take(3).toList();

        final p = palette;

        return RefreshIndicator(
          color: p.aquaAccent,
          backgroundColor: p.surfaceContainer,
          onRefresh: () async => onRefresh(),
          child: Container(
            color: p.surface,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 96),
              children: [
                // Encabezado + pill AWS En vivo
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ja’Map · Mérida',
                            style: TextStyle(
                              color: p.onSurface,
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Monitoreo hídrico y deduplicación geoespacial',
                            style: TextStyle(
                              color: p.onSurfaceVariant,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 5),
                      decoration: BoxDecoration(
                        color: p.aquaTint,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: p.aquaAccent.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.circle,
                            size: 7,
                            color: p.aquaAccent,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'AWS En vivo',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: p.aquaAccent,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Bento Grid 2x2 KPIs
                Row(
                  children: [
                    Expanded(
                      child: _KpiTile(
                        palette: p,
                        icon: Icons.water_drop_outlined,
                        iconColor: p.aquaAccent,
                        tag: 'LIVE',
                        tagColor: p.aquaAccent,
                        tagBg: p.aquaTint,
                        value: '$total',
                        title: 'Incidencias',
                        subtitle: '$activas activas',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _KpiTile(
                        palette: p,
                        icon: Icons.priority_high_rounded,
                        iconColor: p.alertOrange,
                        tag: 'CRÍTICO',
                        tagColor: p.alertOrange,
                        tagBg: p.orangeTint,
                        value: '$prioridadAlta',
                        valueColor: p.alertOrange,
                        title: 'Prioridad alta',
                        subtitle: 'Atención inmediata',
                        borderColor: p.alertOrange.withValues(alpha: 0.65),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: _KpiTile(
                        palette: p,
                        icon: Icons.hub_outlined,
                        iconColor: p.koiGold,
                        tag: '50m',
                        tagColor: p.koiGold,
                        tagBg: p.goldTint,
                        value: '$totalReportes',
                        valueColor: p.koiGold,
                        title: 'Reportes',
                        subtitle: 'deduplicados 50m',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _KpiTile(
                        palette: p,
                        icon: Icons.payments_outlined,
                        iconColor: p.aquaAccent,
                        tag: 'MXN',
                        tagColor: p.onSurfaceVariant,
                        tagBg: p.surfaceContainerHigh,
                        value: _formatCostCompact(costoTotal),
                        valueColor: p.aquaAccent,
                        title: 'Costo estimado',
                        subtitle: 'MXN acumulado',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // Distribución por tipo (Donut + barras)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: p.surfaceContainer,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: p.outline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Distribución por tipo',
                            style: TextStyle(
                              color: p.onSurface,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            'Total: $total',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: p.onSurfaceVariant,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          SizedBox(
                            width: 96,
                            height: 96,
                            child: CustomPaint(
                              painter: _DonutChartPainter(
                                trackColor: p.outlineSubtle,
                                segments: [
                                  _DonutSegment(cVia.toDouble(), p.primary),
                                  _DonutSegment(cToma.toDouble(), p.koiGold),
                                  _DonutSegment(cSin.toDouble(), p.alertOrange),
                                  _DonutSegment(cBaja.toDouble(), p.infoBlue),
                                ],
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '$total',
                                      style: TextStyle(
                                        fontFamily: 'monospace',
                                        color: p.onSurface,
                                        fontSize: 19,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Text(
                                      'casos',
                                      style: TextStyle(
                                        color: p.onSurfaceVariant,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              children: [
                                _TypeBarRow(
                                  palette: p,
                                  label: 'Vía pública ($cVia)',
                                  count: cVia,
                                  total: total,
                                  color: p.aquaAccent,
                                ),
                                const SizedBox(height: 8),
                                _TypeBarRow(
                                  palette: p,
                                  label: 'Toma domic. ($cToma)',
                                  count: cToma,
                                  total: total,
                                  color: p.koiGold,
                                ),
                                const SizedBox(height: 8),
                                _TypeBarRow(
                                  palette: p,
                                  label: 'Sin servicio ($cSin)',
                                  count: cSin,
                                  total: total,
                                  color: p.alertOrange,
                                ),
                                const SizedBox(height: 8),
                                _TypeBarRow(
                                  palette: p,
                                  label: 'Baja presión ($cBaja)',
                                  count: cBaja,
                                  total: total,
                                  color: p.infoBlue,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                // Colonias críticas
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Colonias críticas',
                      style: TextStyle(
                        color: p.onSurface,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    TextButton(
                      onPressed: onVerTodas,
                      child: Text(
                        'Ver todas',
                        style: TextStyle(
                          fontFamily: 'monospace',
                          color: p.aquaAccent,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                for (int i = 0; i < topCriticas.length; i++) ...[
                  _CriticaCard(
                    palette: p,
                    rank: i + 1,
                    item: topCriticas[i],
                    onTap: () async {
                      final changed = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => IncidenciaDetalleScreen(
                            incidenciaId: topCriticas[i].id,
                            apiService: apiService,
                          ),
                        ),
                      );
                      if (changed == true) onRefresh();
                    },
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _KpiTile extends StatelessWidget {
  final JaMapPalette palette;
  final IconData icon;
  final Color iconColor;
  final String tag;
  final Color tagColor;
  final Color tagBg;
  final String value;
  final Color? valueColor;
  final String title;
  final String subtitle;
  final Color? borderColor;

  const _KpiTile({
    required this.palette,
    required this.icon,
    required this.iconColor,
    required this.tag,
    required this.tagColor,
    required this.tagBg,
    required this.value,
    this.valueColor,
    required this.title,
    required this.subtitle,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderColor ?? p.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, size: 18, color: iconColor),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: tagBg,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  tag,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: tagColor,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: TextStyle(
              fontFamily: 'monospace',
              color: valueColor ?? p.onSurface,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            title,
            style: TextStyle(
              color: p.onSurface,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            subtitle,
            style: TextStyle(
              color: p.onSurfaceVariant,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _TypeBarRow extends StatelessWidget {
  final JaMapPalette palette;
  final String label;
  final int count;
  final int total;
  final Color color;

  const _TypeBarRow({
    required this.palette,
    required this.label,
    required this.count,
    required this.total,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final pct = total == 0 ? 0.0 : (count / total).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: TextStyle(
                color: p.onSurface,
                fontSize: 11.5,
              ),
            ),
            Text(
              '${(pct * 100).round()}%',
              style: TextStyle(
                fontFamily: 'monospace',
                color: color,
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: pct,
            minHeight: 5,
            backgroundColor: p.outlineSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
      ],
    );
  }
}

class _CriticaCard extends StatelessWidget {
  final JaMapPalette palette;
  final int rank;
  final IncidenciaResumen item;
  final VoidCallback onTap;

  const _CriticaCard({
    required this.palette,
    required this.rank,
    required this.item,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final isHigh = item.esPrioridadAlta;
    final accent = isHigh ? p.alertOrange : p.koiGold;

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: p.surfaceContainer,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: rank == 1
                ? p.alertOrange.withValues(alpha: 0.6)
                : p.outline,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: accent.withValues(alpha: 0.6)),
              ),
              alignment: Alignment.center,
              child: Text(
                '$rank',
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${item.colonia ?? 'Mérida'} · ${item.calle ?? 'Sin calle'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: p.onSurface,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.totalReportes} reportes · ${item.tipoLabel}',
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
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                isHigh ? 'Alta' : 'Media',
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: isHigh ? Colors.white : JaMapTokens.surface,
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Text(
              'P${item.prioridad}',
              style: TextStyle(
                fontFamily: 'monospace',
                color: accent,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DonutSegment {
  final double value;
  final Color color;

  const _DonutSegment(this.value, this.color);
}

class _DonutChartPainter extends CustomPainter {
  final List<_DonutSegment> segments;
  final Color trackColor;

  const _DonutChartPainter({
    required this.segments,
    this.trackColor = JaMapTokens.outlineSubtle,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final total = segments.fold<double>(0, (s, e) => s + e.value);
    final rect = Rect.fromCircle(
      center: Offset(size.width / 2, size.height / 2),
      radius: (math.min(size.width, size.height) / 2) - 8,
    );

    final bgPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10;
    canvas.drawArc(rect, 0, math.pi * 2, false, bgPaint);

    if (total <= 0) return;

    double startAngle = -math.pi / 2;
    for (final seg in segments) {
      if (seg.value <= 0) continue;
      final sweep = (seg.value / total) * math.pi * 2;
      final paint = Paint()
        ..color = seg.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..strokeCap = StrokeCap.butt;
      canvas.drawArc(rect, startAngle, sweep - 0.04, false, paint);
      startAngle += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutChartPainter oldDelegate) =>
      oldDelegate.segments != segments;
}
