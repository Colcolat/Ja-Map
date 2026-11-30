import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../auth/screens/login_screen.dart';
import '../../perfil/screens/settings_screen.dart';
import '../../../core/theme/jamap_tokens.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/server_unavailable_view.dart';
import '../../../core/widgets/water_lottie_indicator.dart';
import '../models/incidencia_resumen.dart';
import '../services/incidencia_api_service.dart';
import 'incidencia_detalle_screen.dart';
import 'incidencia_form_screen.dart';

/// Catalogo profesional de incidencias en estetica oscura estanque/ASCII:
/// - Tarjetas modernas con Image.network + errorBuilder y badge "Prioridad alta".
/// - Buscador por calle/colonia (`q`) + busqueda por voz (`speech_to_text`, +3 pts).
/// - Chips de filtro por categoria (`tipo`) y animacion Lottie en carga/vacio (+2 pts).
/// - Vista amigable "Servidor no disponible" con boton "Reintentar".
class IncidenciasScreen extends StatefulWidget {
  final IncidenciaApiService? apiService;
  final Future<void> Function()? onSignOut;
  final bool embedded;
  final VoidCallback? onDataMutated;

  const IncidenciasScreen({
    super.key,
    this.apiService,
    this.onSignOut,
    this.embedded = false,
    this.onDataMutated,
  });

  @override
  State<IncidenciasScreen> createState() => _IncidenciasScreenState();
}

class _IncidenciasScreenState extends State<IncidenciasScreen> {
  static const List<({String? value, String label})> _categorias = [
    (value: null, label: 'Todas'),
    (value: 'FUGA_VIA_PUBLICA', label: 'Vía pública'),
    (value: 'FUGA_TOMA_DOMICILIARIA', label: 'Toma domic.'),
    (value: 'SIN_SERVICIO', label: 'Sin servicio'),
    (value: 'BAJA_PRESION', label: 'Baja presión'),
  ];

  late final IncidenciaApiService _apiService;
  final _searchCtrl = TextEditingController();
  final _speech = SpeechToText();
  Timer? _searchDebounce;

  String? _selectedTipo;
  String _searchQuery = '';
  bool _isListening = false;
  late Future<List<IncidenciaResumen>> _incidenciasFuture;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? IncidenciaApiService();
    _incidenciasFuture = _cargarIncidencias();
  }

  Future<List<IncidenciaResumen>> _cargarIncidencias() {
    return _apiService.fetchIncidencias(
      tipo: _selectedTipo,
      q: _searchQuery.isEmpty ? null : _searchQuery,
    );
  }

  void _recargar() {
    setState(() {
      _incidenciasFuture = _cargarIncidencias();
    });
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      setState(() {
        _searchQuery = value.trim();
        _incidenciasFuture = _cargarIncidencias();
      });
    });
  }

  void _onSelectTipo(String? tipo) {
    if (_selectedTipo == tipo) return;
    setState(() {
      _selectedTipo = tipo;
      _incidenciasFuture = _cargarIncidencias();
    });
  }

  Future<void> _toggleVoiceSearch() async {
    if (_isListening) {
      await _speech.stop();
      if (mounted) setState(() => _isListening = false);
      return;
    }

    try {
      final available = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') && mounted) {
            setState(() => _isListening = false);
          }
        },
        onError: (_) {
          if (mounted) setState(() => _isListening = false);
        },
      );

      if (!available) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Reconocimiento de voz no disponible en este dispositivo.',
              style: TextStyle(fontFamily: 'monospace'),
            ),
            backgroundColor: Color(0xFF991B1B),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      if (mounted) setState(() => _isListening = true);
      await _speech.listen(
        listenOptions: SpeechListenOptions(
          listenMode: ListenMode.search,
          cancelOnError: true,
        ),
        onResult: (result) {
          if (!mounted) return;
          final words = result.recognizedWords.trim();
          _searchCtrl.text = words;
          _searchCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: words.length),
          );
          setState(() {
            _searchQuery = words;
            _incidenciasFuture = _cargarIncidencias();
            if (result.finalResult) {
              _isListening = false;
            }
          });
        },
      );
    } catch (_) {
      if (mounted) setState(() => _isListening = false);
    }
  }

  Future<void> _abrirNuevoReporte() async {
    final created = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => IncidenciaFormScreen(apiService: _apiService),
      ),
    );
    if (created == true && mounted) {
      _recargar();
      widget.onDataMutated?.call();
    }
  }

  Future<void> _abrirDetalle(IncidenciaResumen item) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => IncidenciaDetalleScreen(
          incidenciaId: item.id,
          apiService: _apiService,
        ),
      ),
    );
    if (changed == true && mounted) {
      _recargar();
      widget.onDataMutated?.call();
    }
  }

  Future<void> _abrirConfiguracion() async {
    final urlChanged = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(onSignOut: widget.onSignOut),
      ),
    );
    if (urlChanged == true && mounted) {
      _recargar();
    }
  }

  Future<void> _cerrarSesion() async {
    if (widget.onSignOut != null) {
      await widget.onSignOut!();
    } else {
      await FirebaseAuth.instance.signOut();
    }
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
    );
  }

  @override
  void dispose() {
    _speech.stop();
    _searchDebounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isLightMode,
      builder: (context, isLight, _) {
        final p = JaMapPalette.current(isLight);
        return Scaffold(
          backgroundColor: p.surface,
          appBar: widget.embedded
              ? null
              : AppBar(
                  backgroundColor: p.surfaceOverlay,
                  foregroundColor: p.onSurface,
                  title: Text(
                    '> Ja’Map · Incidencias',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: p.aquaAccent,
                    ),
                  ),
                  bottom: PreferredSize(
                    preferredSize: const Size.fromHeight(1),
                    child: Container(height: 1, color: p.outline),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Actualizar',
                      icon: Icon(Icons.refresh_rounded, color: p.aquaAccent),
                      onPressed: _recargar,
                    ),
                    IconButton(
                      tooltip: 'Configuración',
                      icon: Icon(Icons.settings_rounded, color: p.aquaAccent),
                      onPressed: _abrirConfiguracion,
                    ),
                    IconButton(
                      tooltip: 'Cerrar sesión',
                      icon: Icon(Icons.logout_rounded, color: p.koiGold),
                      onPressed: _cerrarSesion,
                    ),
                  ],
                ),
          floatingActionButton: FloatingActionButton.extended(
            backgroundColor: p.primary,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(color: p.aquaAccent, width: 1.2),
            ),
            onPressed: _abrirNuevoReporte,
            icon: const Icon(Icons.add_rounded),
            label: const Text(
              'Nuevo reporte',
              style: TextStyle(
                  fontFamily: 'monospace', fontWeight: FontWeight.bold),
            ),
          ),
          body: Column(
            children: [
              // Barra de búsqueda + micrófono + chips de categoría
              Container(
                color: p.surfaceOverlay,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _searchCtrl,
                            onChanged: _onSearchChanged,
                            style: TextStyle(
                              color: p.onSurface,
                              fontFamily: 'monospace',
                              fontSize: 13.5,
                            ),
                            cursorColor: p.aquaAccent,
                            decoration: InputDecoration(
                              hintText: _isListening
                                  ? 'Escuchando voz...'
                                  : 'Buscar por calle o colonia...',
                              hintStyle: TextStyle(
                                color: _isListening
                                    ? p.aquaAccent
                                    : p.onSurfaceVariant,
                                fontFamily: 'monospace',
                                fontSize: 13,
                              ),
                              prefixIcon: Icon(
                                Icons.search_rounded,
                                color: p.aquaAccent,
                                size: 20,
                              ),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: Icon(
                                        Icons.close_rounded,
                                        color: p.onSurfaceVariant,
                                        size: 18,
                                      ),
                                      onPressed: () {
                                        _searchCtrl.clear();
                                        _searchDebounce?.cancel();
                                        setState(() {
                                          _searchQuery = '';
                                          _incidenciasFuture =
                                              _cargarIncidencias();
                                        });
                                      },
                                    )
                                  : null,
                              filled: true,
                              fillColor: p.surfaceContainer,
                              isDense: true,
                              contentPadding:
                                  const EdgeInsets.symmetric(vertical: 11),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color:
                                      _isListening ? p.aquaAccent : p.outline,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide(
                                  color: p.aquaAccent,
                                  width: 1.3,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Búsqueda por voz',
                          style: IconButton.styleFrom(
                            backgroundColor:
                                _isListening ? p.alertOrange : p.aquaTint,
                            foregroundColor:
                                _isListening ? Colors.white : p.aquaAccent,
                            shape: const CircleBorder(),
                            side: BorderSide(
                              color: _isListening
                                  ? p.alertOrange
                                  : p.aquaAccent.withValues(alpha: 0.75),
                              width: 1.2,
                            ),
                          ),
                          onPressed: _toggleVoiceSearch,
                          icon: Icon(
                            _isListening
                                ? Icons.mic_rounded
                                : Icons.mic_none_rounded,
                            size: 21,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _categorias.length,
                        separatorBuilder: (_, _) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final cat = _categorias[index];
                          final selected = _selectedTipo == cat.value;
                          return ChoiceChip(
                            label: Text(
                              cat.label,
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12,
                                fontWeight: selected
                                    ? FontWeight.bold
                                    : FontWeight.w500,
                                color: selected
                                    ? Colors.white
                                    : p.onSurfaceVariant,
                              ),
                            ),
                            selected: selected,
                            selectedColor: p.primary,
                            backgroundColor: p.surfaceContainer,
                            side: BorderSide(
                              color: selected ? p.aquaAccent : p.outline,
                            ),
                            showCheckmark: false,
                            onSelected: (_) => _onSelectTipo(cat.value),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),

              // Lista de tarjetas
              Expanded(
                child: FutureBuilder<List<IncidenciaResumen>>(
                  future: _incidenciasFuture,
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: WaterLottieIndicator(
                          label: 'Cargando reportes de Mérida...',
                        ),
                      );
                    }
                    if (snapshot.hasError) {
                      return ServerUnavailableView(onRetry: _recargar);
                    }

                    final incidencias = snapshot.data ?? const [];
                    if (incidencias.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const WaterLottieIndicator(
                                size: 92,
                                repeat: false,
                                label:
                                    'No se encontraron incidencias con esos filtros.',
                              ),
                              if (_selectedTipo != null ||
                                  _searchQuery.isNotEmpty) ...[
                                const SizedBox(height: 12),
                                TextButton(
                                  onPressed: () {
                                    _searchCtrl.clear();
                                    setState(() {
                                      _selectedTipo = null;
                                      _searchQuery = '';
                                      _incidenciasFuture = _cargarIncidencias();
                                    });
                                  },
                                  child: Text(
                                    'Limpiar filtros',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      color: p.aquaAccent,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }

                    return RefreshIndicator(
                      color: p.aquaAccent,
                      backgroundColor: p.surfaceContainer,
                      onRefresh: () async => _recargar(),
                      child: ListView.separated(
                        padding: const EdgeInsets.fromLTRB(14, 12, 14, 88),
                        itemCount: incidencias.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 14),
                        itemBuilder: (context, index) {
                          final item = incidencias[index];
                          return _IncidenciaCard(
                            item: item,
                            palette: p,
                            onTap: () => _abrirDetalle(item),
                          );
                        },
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _IncidenciaCard extends StatelessWidget {
  final IncidenciaResumen item;
  final JaMapPalette palette;
  final VoidCallback onTap;

  const _IncidenciaCard({
    required this.item,
    required this.palette,
    required this.onTap,
  });

  Color _estadoColor(String estado) {
    switch (estado) {
      case 'ABIERTA':
        return const Color(0xFFEA580C);
      case 'ASIGNADA':
        return const Color(0xFFF59E0B);
      case 'EN_REPARACION':
        return const Color(0xFF0284C7);
      case 'CERRADA':
        return const Color(0xFF16A34A);
      default:
        return const Color(0xFF64748B);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final estadoColor = _estadoColor(item.estado);

    return Container(
      decoration: BoxDecoration(
        color: p.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: item.esPrioridadAlta
              ? p.alertOrange.withValues(alpha: 0.65)
              : p.outline,
          width: item.esPrioridadAlta ? 1.3 : 1.0,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Imagen superior desde imageUrl (Supabase Storage / URL publica) con errorBuilder
          SizedBox(
            height: 150,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (item.imageUrl != null && item.imageUrl!.trim().isNotEmpty)
                  Image.network(
                    item.imageUrl!,
                    fit: BoxFit.cover,
                    cacheWidth: 720,
                    gaplessPlayback: true,
                    loadingBuilder: (context, child, progress) {
                      if (progress == null) return child;
                      return Container(
                        color: const Color(0xFF091616),
                        alignment: Alignment.center,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF5EEAD4),
                        ),
                      );
                    },
                    errorBuilder: (_, _, _) => _ImageFallback(label: item.tipoLabel),
                  )
                else
                  _ImageFallback(label: item.tipoLabel),

                // Degradado inferior sobre la foto para legibilidad de badges
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: 54,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          const Color(0xFF061010).withValues(alpha: 0.88),
                        ],
                      ),
                    ),
                  ),
                ),

                // Badges superiores: Estado + Prioridad alta
                Positioned(
                  top: 10,
                  left: 10,
                  right: 10,
                  child: Row(
                    children: [
                      _PillBadge(
                        label: item.estadoLabel.toUpperCase(),
                        background: estadoColor.withValues(alpha: 0.92),
                        foreground: Colors.white,
                      ),
                      const Spacer(),
                      if (item.esPrioridadAlta)
                        const _PillBadge(
                          label: 'Prioridad alta',
                          background: Color(0xFFEA580C),
                          foreground: Colors.white,
                          icon: Icons.warning_amber_rounded,
                        ),
                    ],
                  ),
                ),

                // ID y prioridad en esquina inferior derecha
                Positioned(
                  bottom: 8,
                  right: 10,
                  child: Text(
                    '#${item.id} · P${item.prioridad}',
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      color: Color(0xFF5EEAD4),
                      fontSize: 11.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Contenido de la tarjeta
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.tipoLabel,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: p.onSurface,
                    fontSize: 15.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 1),
                      child: Icon(
                        Icons.location_on_outlined,
                        size: 16,
                        color: p.aquaAccent,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        item.direccionFormateada,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          color: p.onSurfaceVariant,
                          fontSize: 12.5,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Icon(
                      Icons.groups_outlined,
                      size: 16,
                      color: p.koiGold,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${item.totalReportes} ${item.totalReportes == 1 ? 'reporte' : 'reportes'}',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: p.koiGold,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    if (item.costoFormateado != null)
                      Text(
                        item.costoFormateado!,
                        style: TextStyle(
                          fontFamily: 'monospace',
                          color: p.aquaAccent,
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
        ),
      ),
    );
  }
}

class _PillBadge extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;

  const _PillBadge({
    required this.label,
    required this.background,
    required this.foreground,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: foreground),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontFamily: 'monospace',
              color: foreground,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageFallback extends StatelessWidget {
  final String label;

  const _ImageFallback({required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xFF091616),
      alignment: Alignment.center,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.water_drop_rounded,
            size: 36,
            color: Color(0xFF234D4B),
          ),
          const SizedBox(height: 6),
          Text(
            '~ $label ~',
            style: const TextStyle(
              fontFamily: 'monospace',
              color: Color(0xFF5E8A88),
              fontSize: 11.5,
            ),
          ),
        ],
      ),
    );
  }
}
