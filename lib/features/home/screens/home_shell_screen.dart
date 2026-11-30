import 'package:flutter/material.dart';
import '../../../core/theme/jamap_tokens.dart';
import '../../chat/screens/ai_chat_tab.dart';
import '../../chat/services/chat_api_service.dart';
import '../../dashboard/screens/dashboard_tab.dart';
import '../../incidencias/models/incidencia_resumen.dart';
import '../../incidencias/screens/incidencias_screen.dart';
import '../../incidencias/services/incidencia_api_service.dart';
import '../../mapa/screens/mapa_merida_tab.dart';
import '../../perfil/screens/settings_screen.dart';

/// Contenedor principal de 4 pestañas fiel al diseño de Google Stitch:
/// 0: Panel (Dashboard + KPIs + Donut)
/// 1: Mapa (Mapa interactivo de Merida con radios de 50m)
/// 2: Reportes (Catalogo CRUD + busqueda por voz + Lottie)
/// 3: IA (Asistente Ja'Map AI conectado a Gemini)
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

class _HomeShellScreenState extends State<HomeShellScreen> {
  late final IncidenciaApiService _apiService;
  late Future<List<IncidenciaResumen>> _allIncidenciasFuture;
  late int _currentIndex;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? IncidenciaApiService();
    _currentIndex = widget.initialIndex;
    _allIncidenciasFuture = _apiService.fetchIncidencias(size: 50);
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
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: JaMapTokens.surface,
      appBar: AppBar(
        backgroundColor: JaMapTokens.surfaceOverlay,
        foregroundColor: JaMapTokens.onSurface,
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: JaMapTokens.aquaTint,
                border: Border.all(
                  color: JaMapTokens.aquaAccent.withValues(alpha: 0.7),
                ),
              ),
              child: const Icon(
                Icons.water_drop_rounded,
                size: 16,
                color: JaMapTokens.aquaAccent,
              ),
            ),
            const SizedBox(width: 9),
            const Text(
              'Ja’Map',
              style: TextStyle(
                color: JaMapTokens.onSurface,
                fontSize: 16,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '· 20.9674°N',
              style: TextStyle(
                fontFamily: 'monospace',
                color: JaMapTokens.onSurfaceVariant,
                fontSize: 11.5,
              ),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: JaMapTokens.outlineSubtle),
        ),
        actions: [
          IconButton(
            tooltip: 'Actualizar',
            icon: const Icon(
              Icons.refresh_rounded,
              color: JaMapTokens.aquaAccent,
              size: 21,
            ),
            onPressed: _refreshSharedData,
          ),
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: IconButton(
              tooltip: 'Configuración',
              style: IconButton.styleFrom(
                backgroundColor: JaMapTokens.surfaceContainer,
                side: const BorderSide(color: JaMapTokens.outline),
              ),
              icon: const Icon(
                Icons.person_outline_rounded,
                color: JaMapTokens.aquaAccent,
                size: 19,
              ),
              onPressed: _abrirConfiguracion,
            ),
          ),
        ],
      ),
      body: IndexedStack(
        index: _currentIndex,
        children: [
          DashboardTab(
            incidenciasFuture: _allIncidenciasFuture,
            apiService: _apiService,
            onRefresh: _refreshSharedData,
            onVerTodas: () => setState(() => _currentIndex = 2),
          ),
          MapaMeridaTab(
            incidenciasFuture: _allIncidenciasFuture,
            apiService: _apiService,
            onRefresh: _refreshSharedData,
          ),
          IncidenciasScreen(
            apiService: _apiService,
            onSignOut: widget.onSignOut,
            embedded: true,
            onDataMutated: _refreshSharedData,
          ),
          AiChatTab(chatApiService: widget.chatApiService),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: JaMapTokens.surfaceOverlay,
          border: Border(
            top: BorderSide(color: JaMapTokens.outline),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
          backgroundColor: JaMapTokens.surfaceOverlay,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: JaMapTokens.aquaAccent,
          unselectedItemColor: JaMapTokens.onSurfaceVariant,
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
  }
}
