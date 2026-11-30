import 'package:flutter/material.dart';
import '../../../core/widgets/server_unavailable_view.dart';
import '../models/incidencia_detalle.dart';
import '../services/incidencia_api_service.dart';
import 'incidencia_form_screen.dart';

/// Pantalla de detalle de incidencia (`GET /api/incidencias/{id}`) con acciones de
/// Editar (`PUT`) y Eliminar (`DELETE`) y lista de reportes ciudadanos vinculados.
class IncidenciaDetalleScreen extends StatefulWidget {
  final int incidenciaId;
  final IncidenciaApiService? apiService;

  const IncidenciaDetalleScreen({
    super.key,
    required this.incidenciaId,
    this.apiService,
  });

  @override
  State<IncidenciaDetalleScreen> createState() => _IncidenciaDetalleScreenState();
}

class _IncidenciaDetalleScreenState extends State<IncidenciaDetalleScreen> {
  static const Color _pondBg = Color(0xFF061010);
  static const Color _cardBg = Color(0xFF0B1C1C);
  static const Color _borderIdle = Color(0xFF234D4B);
  static const Color _accentAqua = Color(0xFF5EEAD4);
  static const Color _accentGold = Color(0xFFF59E0B);
  static const Color _textLight = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF7FA6A4);

  late final IncidenciaApiService _apiService;
  late Future<IncidenciaDetalle> _detalleFuture;
  bool _changed = false;
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? IncidenciaApiService();
    _detalleFuture = _apiService.fetchDetalle(widget.incidenciaId);
  }

  void _recargar() {
    setState(() {
      _detalleFuture = _apiService.fetchDetalle(widget.incidenciaId);
    });
  }

  Future<void> _editar(IncidenciaDetalle detalle) async {
    final updated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => IncidenciaFormScreen(
          incidencia: detalle,
          apiService: _apiService,
        ),
      ),
    );
    if (updated == true && mounted) {
      _changed = true;
      _recargar();
    }
  }

  Future<void> _confirmarYEliminar(IncidenciaDetalle detalle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: _cardBg,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: _borderIdle),
        ),
        title: const Text(
          '> Eliminar incidencia',
          style: TextStyle(
            fontFamily: 'monospace',
            color: Color(0xFFF87171),
            fontSize: 16,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          '¿Seguro que deseas eliminar la incidencia #${detalle.id} (${detalle.tipoLabel}) y sus ${detalle.totalReportes} reportes? Esta acción no se puede deshacer.',
          style: const TextStyle(color: _textMuted, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text(
              'Cancelar',
              style: TextStyle(color: _textMuted, fontFamily: 'monospace'),
            ),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF991B1B)),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text(
              'Eliminar',
              style: TextStyle(fontFamily: 'monospace'),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _deleting = true);
    try {
      await _apiService.eliminarIncidencia(detalle.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Incidencia #${detalle.id} eliminada de PostgreSQL.',
            style: const TextStyle(fontFamily: 'monospace'),
          ),
          backgroundColor: const Color(0xFF14532D),
        ),
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error al eliminar: $e',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          backgroundColor: const Color(0xFF991B1B),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pop(context, _changed);
        }
      },
      child: FutureBuilder<IncidenciaDetalle>(
        future: _detalleFuture,
        builder: (context, snapshot) {
          final detalle = snapshot.data;

          return Scaffold(
            backgroundColor: _pondBg,
            appBar: AppBar(
              backgroundColor: const Color(0xFF0A1717),
              foregroundColor: _textLight,
              title: Text(
                '> Incidencia #${widget.incidenciaId}',
                style: const TextStyle(
                  fontFamily: 'monospace',
                  color: _accentAqua,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(height: 1, color: _borderIdle),
              ),
              actions: [
                if (detalle != null && !_deleting) ...[
                  IconButton(
                    tooltip: 'Editar',
                    icon: const Icon(Icons.edit_rounded, color: _accentAqua),
                    onPressed: () => _editar(detalle),
                  ),
                  IconButton(
                    tooltip: 'Eliminar',
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      color: Color(0xFFF87171),
                    ),
                    onPressed: () => _confirmarYEliminar(detalle),
                  ),
                ],
              ],
            ),
            body: _buildBody(snapshot),
          );
        },
      ),
    );
  }

  Widget _buildBody(AsyncSnapshot<IncidenciaDetalle> snapshot) {
    if (snapshot.connectionState == ConnectionState.waiting || _deleting) {
      return const Center(
        child: CircularProgressIndicator(color: _accentAqua),
      );
    }
    if (snapshot.hasError) {
      return ServerUnavailableView(onRetry: _recargar);
    }

    final detalle = snapshot.data!;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Imagen principal (mismo cacheWidth: 720 que Reportes para cache instantaneo)
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: SizedBox(
              height: 190,
              child: detalle.imageUrl != null && detalle.imageUrl!.trim().isNotEmpty
                  ? Image.network(
                      detalle.imageUrl!,
                      fit: BoxFit.cover,
                      cacheWidth: 720,
                      gaplessPlayback: true,
                      loadingBuilder: (context, child, progress) {
                        if (progress == null) return child;
                        final value = progress.expectedTotalBytes != null
                            ? progress.cumulativeBytesLoaded /
                                progress.expectedTotalBytes!
                            : null;
                        return Container(
                          color: const Color(0xFF091616),
                          alignment: Alignment.center,
                          child: CircularProgressIndicator(
                            value: value,
                            strokeWidth: 2.2,
                            color: _accentAqua,
                          ),
                        );
                      },
                      errorBuilder: (_, _, _) => _fallbackBanner(detalle.tipoLabel),
                    )
                  : _fallbackBanner(detalle.tipoLabel),
            ),
          ),
          const SizedBox(height: 16),

          // Ficha principal
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _borderIdle),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        detalle.tipoLabel,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          color: _textLight,
                          fontSize: 16.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        detalle.estadoLabel.toUpperCase(),
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _infoRow(Icons.location_on_outlined, detalle.direccionFormateada),
                if (detalle.latitud != null && detalle.longitud != null)
                  _infoRow(
                    Icons.gps_fixed_rounded,
                    '${detalle.latitud!.toStringAsFixed(5)}, ${detalle.longitud!.toStringAsFixed(5)}',
                  ),
                _infoRow(
                  Icons.priority_high_rounded,
                  'Prioridad: ${detalle.prioridad}/100${detalle.esPrioridadAlta ? ' (Prioridad alta)' : ''}',
                  highlight: detalle.esPrioridadAlta,
                ),
                if (detalle.costoFormateado != null)
                  _infoRow(
                    Icons.payments_outlined,
                    'Costo estimado: ${detalle.costoFormateado}',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          // Reportes vinculados
          Text(
            '[ REPORTES VINCULADOS (${detalle.reportes.length}) ]',
            style: const TextStyle(
              fontFamily: 'monospace',
              color: _accentAqua,
              fontSize: 13,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),

          if (detalle.reportes.isEmpty)
            const Text(
              'Sin reportes individuales registrados.',
              style: TextStyle(fontFamily: 'monospace', color: _textMuted, fontSize: 12.5),
            )
          else
            ...detalle.reportes.map(
              (r) => Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: _borderIdle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '#${r.id} · ${r.origen}',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            color: _accentGold,
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        if (r.fechaReporte != null)
                          Text(
                            '${r.fechaReporte!.day.toString().padLeft(2, '0')}/${r.fechaReporte!.month.toString().padLeft(2, '0')}/${r.fechaReporte!.year}',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              color: _textMuted,
                              fontSize: 11,
                            ),
                          ),
                      ],
                    ),
                    if (r.comentario != null && r.comentario!.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        r.comentario!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          color: _textLight,
                          fontSize: 12.5,
                        ),
                      ),
                    ],
                    if (r.direccionCapturada != null &&
                        r.direccionCapturada!.trim().isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        r.direccionCapturada!,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          color: _textMuted,
                          fontSize: 11.5,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _infoRow(IconData icon, String text, {bool highlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 16,
            color: highlight ? const Color(0xFFEA580C) : _accentAqua,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontFamily: 'monospace',
                color: highlight ? const Color(0xFFFB923C) : _textMuted,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fallbackBanner(String label) {
    return Container(
      color: _cardBg,
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.water_drop_rounded, size: 42, color: _borderIdle),
          const SizedBox(height: 6),
          Text(
            '~ $label ~',
            style: const TextStyle(
              fontFamily: 'monospace',
              color: _textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
