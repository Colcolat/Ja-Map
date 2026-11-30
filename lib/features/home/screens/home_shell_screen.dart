import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../../../core/theme/jamap_tokens.dart';
import '../../../core/theme/theme_controller.dart';
import '../../../core/widgets/water_wave_overlay.dart';
import '../../chat/screens/ai_chat_tab.dart';
import '../../chat/services/chat_api_service.dart';
import '../../dashboard/screens/dashboard_tab.dart';
import '../../incidencias/models/incidencia_resumen.dart';
import '../../incidencias/screens/incidencias_screen.dart';
import '../../incidencias/services/incidencia_api_service.dart';
import '../../mapa/screens/mapa_merida_tab.dart';
import '../../perfil/screens/settings_screen.dart';

/// Contenedor principal de 4 pestañas fiel al diseño de Google Stitch:
/// - Transicion con la misma ola gradiente ASCII del Login al cambiar de pestaña.
/// - Boton de Modo Claro / Modo Oscuro en el AppBar.
/// 0: Panel · 1: Mapa · 2: Reportes · 3: IA
class HomeShellScreen extends StatefulWidget {
  final IncidenciaApiService? apiService;
  final ChatApiService? chatApiService;
  final Future<void> Function()? onSignOut;
  final int initialIndex;

  const HomeShellScreen({
    super.key,
    this.apiService,
    this.chatApiService,
    this.onSignOut,
    this.initialIndex = 0,
  });

  @override
  State<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends State<HomeShellScreen>
    with SingleTickerProviderStateMixin {
  late final IncidenciaApiService _apiService;
  late final AnimationController _waveCtrl;
  late Future<List<IncidenciaResumen>> _allIncidenciasFuture;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? IncidenciaApiService();
    _currentIndex = widget.initialIndex;
    _allIncidenciasFuture = _apiService.fetchIncidencias(size: 50);
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
      value: 1.0,
    );
  }

  void _selectTab(int index) {
    if (index == _currentIndex) return;
    setState(() => _currentIndex = index);
    _waveCtrl.forward(from: 0.0);
  }

  void _refreshSharedData() {
    setState(() {
      _allIncidenciasFuture = _apiService.fetchIncidencias(size: 50);
    });
  }

  Future<void> _abrirConfiguracion() async {
    final urlChanged = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SettingsScreen(onSignOut: widget.onSignOut),
      ),
    );
    if (urlChanged == true && mounted) {
      _refreshSharedData();
    }
  }

  @override
  void dispose() {
    _waveCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ThemeController.isLightMode,
      builder: (context, isLight, _) {
        final palette = JaMapPalette.current(isLight);

        return Scaffold(
          backgroundColor: palette.surface,
          appBar: AppBar(
            backgroundColor: palette.surfaceOverlay,
            foregroundColor: palette.onSurface,
            elevation: 0,
            titleSpacing: 16,
            title: Row(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.aquaTint,
                    border: Border.all(
                      color: palette.aquaAccent.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Icon(
                    Icons.water_drop_rounded,
                    size: 16,
                    color: palette.aquaAccent,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  'Ja’Map',
                  style: TextStyle(
                    color: palette.onSurface,
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '· 20.9674°N',
                  style: TextStyle(
                    fontFamily: 'monospace',
                    color: palette.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ],
            ),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: palette.outlineSubtle),
            ),
            actions: [
              IconButton(
                tooltip: isLight ? 'Modo oscuro' : 'Modo claro',
                icon: Icon(
                  isLight ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                  color: palette.koiGold,
                  size: 20,
                ),
                onPressed: ThemeController.toggle,
              ),
              IconButton(
                tooltip: 'Actualizar',
                icon: Icon(
                  Icons.refresh_rounded,
                  color: palette.aquaAccent,
                  size: 21,
                ),
                onPressed: _refreshSharedData,
              ),
              Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _AppBarUserAvatarButton(
                  palette: palette,
                  onTap: _abrirConfiguracion,
                ),
              ),
            ],
          ),
          body: Stack(
            children: [
              IndexedStack(
                index: _currentIndex,
                children: [
                  DashboardTab(
                    incidenciasFuture: _allIncidenciasFuture,
                    apiService: _apiService,
                    onRefresh: _refreshSharedData,
                    onVerTodas: () => _selectTab(2),
                    palette: palette,
                  ),
                  MapaMeridaTab(
                    incidenciasFuture: _allIncidenciasFuture,
                    apiService: _apiService,
                    onRefresh: _refreshSharedData,
                    palette: palette,
                  ),
                  IncidenciasScreen(
                    apiService: _apiService,
                    onSignOut: widget.onSignOut,
                    embedded: true,
                    onDataMutated: _refreshSharedData,
                  ),
                  AiChatTab(
                    chatApiService: widget.chatApiService,
                    palette: palette,
                  ),
                ],
              ),
              // Ola ASCII de agua al cambiar entre pestañas (nunca bloquea toques)
              Positioned.fill(
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _waveCtrl,
                    builder: (context, _) {
                      if (_waveCtrl.value >= 0.99) {
                        return const SizedBox.shrink();
                      }
                      return CustomPaint(
                        painter: WaterWaveTransitionPainter(
                          progress: _waveCtrl.value,
                          isLight: isLight,
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            decoration: BoxDecoration(
              color: palette.surfaceOverlay,
              border: Border(
                top: BorderSide(color: palette.outline),
              ),
            ),
            child: BottomNavigationBar(
              currentIndex: _currentIndex,
              onTap: _selectTab,
              backgroundColor: palette.surfaceOverlay,
              type: BottomNavigationBarType.fixed,
              selectedItemColor: palette.aquaAccent,
              unselectedItemColor: palette.onSurfaceVariant,
              selectedLabelStyle: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
                fontWeight: FontWeight.bold,
              ),
              unselectedLabelStyle: const TextStyle(
                fontFamily: 'monospace',
                fontSize: 11,
              ),
              items: const [
                BottomNavigationBarItem(
                  icon: Icon(Icons.dashboard_outlined),
                  activeIcon: Icon(Icons.dashboard_rounded),
                  label: 'Panel',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.map_outlined),
                  activeIcon: Icon(Icons.map_rounded),
                  label: 'Mapa',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.assignment_outlined),
                  activeIcon: Icon(Icons.assignment_rounded),
                  label: 'Reportes',
                ),
                BottomNavigationBarItem(
                  icon: Icon(Icons.auto_awesome_outlined),
                  activeIcon: Icon(Icons.auto_awesome_rounded),
                  label: 'IA',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Avatar circular en el AppBar que muestra la foto real de Firebase/Google
/// (igual que en el Gafete de Perfil), con iniciales o icono de respaldo.
class _AppBarUserAvatarButton extends StatelessWidget {
  final JaMapPalette palette;
  final VoidCallback onTap;

  const _AppBarUserAvatarButton({
    required this.palette,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    String? photoUrl;
    String? initials;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        photoUrl = user.photoURL?.trim();
        final base = (user.displayName?.trim().isNotEmpty == true)
            ? user.displayName!.trim()
            : (user.email?.split('@').first ?? '').trim();
        if (base.isNotEmpty) {
          final parts = base.split(RegExp(r'\s+'));
          initials = parts.length >= 2
              ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
              : base.substring(0, base.length >= 2 ? 2 : 1).toUpperCase();
        }
      }
    } catch (_) {
      // Firebase no inicializado en pruebas de widgets
    }

    Widget fallback() {
      if (initials != null && initials.isNotEmpty) {
        return Center(
          child: Text(
            initials,
            style: TextStyle(
              fontFamily: 'monospace',
              color: palette.aquaAccent,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
      }
      return Icon(
        Icons.person_outline_rounded,
        color: palette.aquaAccent,
        size: 19,
      );
    }

    return Tooltip(
      message: 'Configuración',
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.surfaceContainer,
            border: Border.all(
              color: palette.aquaAccent.withValues(alpha: 0.75),
              width: 1.4,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: (photoUrl != null && photoUrl.isNotEmpty)
              ? Image.network(
                  photoUrl,
                  fit: BoxFit.cover,
                  cacheWidth: 96,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => fallback(),
                )
              : fallback(),
        ),
      ),
    );
  }
}
