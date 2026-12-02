import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../core/config/api_config.dart';
import '../../auth/screens/login_screen.dart';

/// Modelo ligero e inmutable para mostrar los datos del usuario autenticado
/// en el Gafete de Perfil (facilita tambien pruebas de widgets sin Firebase).
class UserProfileData {
  final String? displayName;
  final String? email;
  final String? photoUrl;
  final String uid;
  final DateTime? creationTime;
  final List<String> providerIds;

  const UserProfileData({
    this.displayName,
    this.email,
    this.photoUrl,
    required this.uid,
    this.creationTime,
    this.providerIds = const [],
  });

  factory UserProfileData.fromFirebaseUser(User user) {
    return UserProfileData(
      displayName: user.displayName,
      email: user.email,
      photoUrl: user.photoURL,
      uid: user.uid,
      creationTime: user.metadata.creationTime,
      providerIds: user.providerData
          .map((p) => p.providerId)
          .where((id) => id.isNotEmpty)
          .toList(),
    );
  }

  String get nombreVisible {
    final name = displayName?.trim();
    if (name != null && name.isNotEmpty) return name;
    final mail = email?.trim();
    if (mail != null && mail.contains('@')) {
      return mail.split('@').first;
    }
    return 'Usuario Ja’Map';
  }

  String get iniciales {
    final base = nombreVisible.trim();
    if (base.isEmpty) return 'JM';
    final parts = base.split(RegExp(r'\s+'));
    if (parts.length >= 2) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return base.substring(0, base.length >= 2 ? 2 : 1).toUpperCase();
  }

  String get proveedorLabel {
    if (providerIds.contains('google.com')) return 'Google';
    if (providerIds.contains('microsoft.com')) return 'Microsoft';
    if (providerIds.contains('password')) return 'Correo y contraseña';
    return 'Firebase Auth';
  }

  String get fechaCreacionFormateada {
    final dt = creationTime?.toLocal();
    if (dt == null) return 'No disponible';
    final dd = dt.day.toString().padLeft(2, '0');
    final mm = dt.month.toString().padLeft(2, '0');
    final yyyy = dt.year.toString();
    final hh = dt.hour.toString().padLeft(2, '0');
    final min = dt.minute.toString().padLeft(2, '0');
    return '$dd/$mm/$yyyy · $hh:$min';
  }
}

/// Pantalla de Configuracion / Preferencias con el Gafete de Perfil
/// (leyendo FirebaseAuth.instance.currentUser), selector de URL del backend
/// (AWS EC2 / Local) y cierre de sesion.
class SettingsScreen extends StatefulWidget {
  final UserProfileData? profileOverride;
  final Future<void> Function()? onSignOut;

  const SettingsScreen({
    super.key,
    this.profileOverride,
    this.onSignOut,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  static const Color _pondBg = Color(0xFF061010);
  static const Color _cardBg = Color(0xFF0B1C1C);
  static const Color _borderIdle = Color(0xFF234D4B);
  static const Color _accentAqua = Color(0xFF5EEAD4);
  static const Color _accentJade = Color(0xFF0D9488);
  static const Color _accentGold = Color(0xFFF59E0B);
  static const Color _textLight = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF7FA6A4);

  late final TextEditingController _apiUrlCtrl;
  bool _signingOut = false;
  bool _urlChanged = false;

  @override
  void initState() {
    super.initState();
    _apiUrlCtrl = TextEditingController(text: ApiConfig.baseUrl);
  }

  UserProfileData? _resolveProfile() {
    if (widget.profileOverride != null) return widget.profileOverride;
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return null;
      return UserProfileData.fromFirebaseUser(user);
    } catch (_) {
      return null;
    }
  }

  Future<void> _copiarUid(String uid) async {
    await Clipboard.setData(ClipboardData(text: uid));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text(
            'UID copiado al portapapeles',
            style: TextStyle(fontFamily: 'monospace'),
          ),
          backgroundColor: Color(0xFF14532D),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _guardarApiUrl() {
    final value = _apiUrlCtrl.text.trim();
    if (value.isEmpty ||
        (!value.startsWith('http://') && !value.startsWith('https://'))) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'Ingresa una URL válida (http:// o https://)',
              style: TextStyle(fontFamily: 'monospace'),
            ),
            backgroundColor: Color(0xFF991B1B),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    ApiConfig.setOverrideBaseUrl(value);
    setState(() {
      _urlChanged = true;
      _apiUrlCtrl.text = ApiConfig.baseUrl;
    });
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Servidor actualizado: ${ApiConfig.baseUrl}',
            style: const TextStyle(fontFamily: 'monospace'),
          ),
          backgroundColor: const Color(0xFF14532D),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  void _restablecerApiUrl() {
    ApiConfig.setOverrideBaseUrl(null);
    setState(() {
      _urlChanged = true;
      _apiUrlCtrl.text = ApiConfig.baseUrl;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'URL restablecida: ${ApiConfig.baseUrl}',
            style: const TextStyle(fontFamily: 'monospace'),
          ),
          backgroundColor: const Color(0xFF14532D),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _cerrarSesion() async {
    setState(() => _signingOut = true);
    try {
      if (widget.onSignOut != null) {
        await widget.onSignOut!();
      } else {
        if (!kIsWeb) {
          try {
            await GoogleSignIn().signOut();
          } catch (_) {
            // Si no inicio con Google, ignorar sin interrumpir signOut de Firebase.
          }
        }
        await FirebaseAuth.instance.signOut();
      }
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _signingOut = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No se pudo cerrar la sesión. Intenta de nuevo.',
            style: TextStyle(fontFamily: 'monospace'),
          ),
          backgroundColor: Color(0xFF991B1B),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    _apiUrlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final profile = _resolveProfile();

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          Navigator.pop(context, _urlChanged);
        }
      },
      child: Scaffold(
        backgroundColor: _pondBg,
        appBar: AppBar(
          backgroundColor: const Color(0xFF0A1717),
          foregroundColor: _textLight,
          leading: IconButton(
            tooltip: 'Volver',
            icon: const Icon(Icons.arrow_back_rounded, color: _accentAqua),
            onPressed: () => Navigator.pop(context, _urlChanged),
          ),
          title: const Text(
            '> Configuración',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: _accentAqua,
            ),
          ),
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(1),
            child: Container(height: 1, color: _borderIdle),
          ),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // === GAFETE DE PERFIL ===
              const _SectionTag(label: 'GAFETE DE PERFIL'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _accentAqua.withValues(alpha: 0.65), width: 1.2),
                ),
                child: profile == null
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          'No hay una sesión activa en Firebase Auth.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: 'monospace',
                            color: _textMuted,
                          ),
                        ),
                      )
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              _ProfileAvatar(profile: profile),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      profile.nombreVisible,
                                      style: const TextStyle(
                                        fontFamily: 'monospace',
                                        color: _textLight,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _accentJade.withValues(alpha: 0.28),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(color: _accentAqua, width: 0.8),
                                      ),
                                      child: Text(
                                        profile.proveedorLabel,
                                        style: const TextStyle(
                                          fontFamily: 'monospace',
                                          color: _accentAqua,
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Container(height: 1, color: _borderIdle),
                          const SizedBox(height: 12),
                          _ProfileInfoRow(
                            icon: Icons.email_outlined,
                            label: 'CORREO',
                            value: profile.email ?? 'Sin correo registrado',
                          ),
                          const SizedBox(height: 10),
                          _ProfileInfoRow(
                            icon: Icons.fingerprint_rounded,
                            label: 'UID',
                            value: profile.uid,
                            trailing: IconButton(
                              tooltip: 'Copiar UID',
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.copy_rounded,
                                size: 17,
                                color: _accentAqua,
                              ),
                              onPressed: () => _copiarUid(profile.uid),
                            ),
                          ),
                          const SizedBox(height: 10),
                          _ProfileInfoRow(
                            icon: Icons.calendar_today_outlined,
                            label: 'CUENTA CREADA',
                            value: profile.fechaCreacionFormateada,
                          ),
                        ],
                      ),
              ),

              const SizedBox(height: 24),

              // === SERVIDOR API (AWS / LOCAL) ===
              const _SectionTag(label: 'SERVIDOR API (AWS / LOCAL)'),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _cardBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _borderIdle),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Endpoint activo del backend Spring Boot:',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: _textMuted,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _apiUrlCtrl,
                      keyboardType: TextInputType.url,
                      style: const TextStyle(
                        color: _textLight,
                        fontFamily: 'monospace',
                        fontSize: 13,
                      ),
                      cursorColor: _accentAqua,
                      decoration: InputDecoration(
                        hintText: 'http://<EC2_IP>:8090/api',
                        hintStyle: const TextStyle(
                          color: _textMuted,
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                        ),
                        prefixIcon: const Icon(
                          Icons.cloud_outlined,
                          color: _accentAqua,
                          size: 19,
                        ),
                        filled: true,
                        fillColor: _pondBg,
                        isDense: true,
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _borderIdle),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: const BorderSide(color: _accentAqua, width: 1.3),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _textMuted,
                              side: const BorderSide(color: _borderIdle),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: _restablecerApiUrl,
                            child: const Text(
                              'Restablecer',
                              style: TextStyle(fontFamily: 'monospace', fontSize: 12.5),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: _accentJade,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                                side: const BorderSide(color: _accentAqua, width: 1),
                              ),
                            ),
                            onPressed: _guardarApiUrl,
                            child: const Text(
                              'Guardar URL',
                              style: TextStyle(
                                fontFamily: 'monospace',
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // === SESION ===
              const _SectionTag(label: 'SESIÓN'),
              const SizedBox(height: 10),
              SizedBox(
                height: 48,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFFCA5A5),
                    backgroundColor: const Color(0xFF2A0E0E),
                    side: const BorderSide(color: Color(0xFFDC2626), width: 1.2),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: _signingOut ? null : _cerrarSesion,
                  icon: _signingOut
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFFFCA5A5),
                          ),
                        )
                      : const Icon(Icons.logout_rounded),
                  label: const Text(
                    'Cerrar sesión',
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 14.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 22),
              const Text(
                'Ja’Map · Reporte y deduplicación geoespacial · Mérida, Yucatán',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'monospace',
                  color: _accentGold,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTag extends StatelessWidget {
  final String label;

  const _SectionTag({required this.label});

  @override
  Widget build(BuildContext context) {
    return Text(
      '+==[ $label ]==+',
      style: const TextStyle(
        fontFamily: 'monospace',
        color: Color(0xFF5EEAD4),
        fontSize: 12.5,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.6,
      ),
    );
  }
}

class _ProfileAvatar extends StatelessWidget {
  final UserProfileData profile;

  const _ProfileAvatar({required this.profile});

  @override
  Widget build(BuildContext context) {
    final photo = profile.photoUrl?.trim();
    Widget fallback() {
      return Container(
        width: 58,
        height: 58,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xFF0D9488).withValues(alpha: 0.35),
          border: Border.all(color: const Color(0xFF5EEAD4), width: 1.5),
        ),
        alignment: Alignment.center,
        child: Text(
          profile.iniciales,
          style: const TextStyle(
            fontFamily: 'monospace',
            color: Color(0xFF5EEAD4),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    if (photo == null || photo.isEmpty) {
      return fallback();
    }

    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF5EEAD4), width: 1.5),
      ),
      clipBehavior: Clip.antiAlias,
      child: Image.network(
        photo,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback(),
      ),
    );
  }
}

class _ProfileInfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  const _ProfileInfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Icon(icon, size: 17, color: const Color(0xFF5EEAD4)),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  color: Color(0xFF7FA6A4),
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  color: Color(0xFFE2E8F0),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}
