import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/incidencia_detalle.dart';
import '../services/incidencia_api_service.dart';

/// Formulario unificado en estetica oscura ASCII para:
/// - Crear un nuevo reporte/incidencia (`POST /api/reportes`, con deduplicacion en backend).
/// - Editar una incidencia existente (`PUT /api/incidencias/{id}`).
class IncidenciaFormScreen extends StatefulWidget {
  final IncidenciaDetalle? incidencia;
  final IncidenciaApiService? apiService;

  const IncidenciaFormScreen({
    super.key,
    this.incidencia,
    this.apiService,
  });

  bool get isEditing => incidencia != null;

  @override
  State<IncidenciaFormScreen> createState() => _IncidenciaFormScreenState();
}

class _IncidenciaFormScreenState extends State<IncidenciaFormScreen> {
  static const Color _pondBg = Color(0xFF061010);
  static const Color _cardBg = Color(0xFF0B1C1C);
  static const Color _borderIdle = Color(0xFF234D4B);
  static const Color _borderFocus = Color(0xFF5EEAD4);
  static const Color _accentAqua = Color(0xFF5EEAD4);
  static const Color _accentJade = Color(0xFF0D9488);
  static const Color _textLight = Color(0xFFE2E8F0);
  static const Color _textMuted = Color(0xFF7FA6A4);
  static const Color _errorRed = Color(0xFFF87171);

  static const List<({String value, String label})> _tipos = [
    (value: 'FUGA_VIA_PUBLICA', label: 'Fuga en vía pública'),
    (value: 'FUGA_TOMA_DOMICILIARIA', label: 'Fuga en toma domiciliaria'),
    (value: 'SIN_SERVICIO', label: 'Sin servicio de agua'),
    (value: 'BAJA_PRESION', label: 'Baja presión'),
  ];

  static const List<({String value, String label})> _estados = [
    (value: 'ABIERTA', label: 'Abierta'),
    (value: 'ASIGNADA', label: 'Asignada'),
    (value: 'EN_REPARACION', label: 'En reparación'),
    (value: 'CERRADA', label: 'Cerrada'),
  ];

  final _formKey = GlobalKey<FormState>();
  late final IncidenciaApiService _apiService;

  late String _tipo;
  late String _estado;
  late final TextEditingController _calleCtrl;
  late final TextEditingController _numeroCtrl;
  late final TextEditingController _cruz1Ctrl;
  late final TextEditingController _cruz2Ctrl;
  late final TextEditingController _coloniaCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final TextEditingController _comentarioCtrl;
  late final TextEditingController _imageUrlCtrl;
  late final TextEditingController _costoCtrl;
  late final TextEditingController _prioridadCtrl;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _apiService = widget.apiService ?? IncidenciaApiService();
    final item = widget.incidencia;

    _tipo = item?.tipo ?? 'FUGA_VIA_PUBLICA';
    _estado = item?.estado ?? 'ABIERTA';
    _calleCtrl = TextEditingController(text: item?.calle ?? '');
    _numeroCtrl = TextEditingController(text: item?.numero ?? '');
    _cruz1Ctrl = TextEditingController(text: item?.cruzamiento1 ?? '');
    _cruz2Ctrl = TextEditingController(text: item?.cruzamiento2 ?? '');
    _coloniaCtrl = TextEditingController(text: item?.colonia ?? '');
    _latCtrl = TextEditingController(
      text: (item?.latitud ?? 20.96737).toStringAsFixed(5),
    );
    _lngCtrl = TextEditingController(
      text: (item?.longitud ?? -89.62374).toStringAsFixed(5),
    );
    _comentarioCtrl = TextEditingController();
    _imageUrlCtrl = TextEditingController(text: item?.imageUrl ?? '');
    _costoCtrl = TextEditingController(
      text: item?.costoEstimado != null ? item!.costoEstimado!.toStringAsFixed(0) : '',
    );
    _prioridadCtrl = TextEditingController(
      text: item != null ? item.prioridad.toString() : '20',
    );
  }

  @override
  void dispose() {
    _calleCtrl.dispose();
    _numeroCtrl.dispose();
    _cruz1Ctrl.dispose();
    _cruz2Ctrl.dispose();
    _coloniaCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _comentarioCtrl.dispose();
    _imageUrlCtrl.dispose();
    _costoCtrl.dispose();
    _prioridadCtrl.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    final lat = double.tryParse(_latCtrl.text.trim());
    final lng = double.tryParse(_lngCtrl.text.trim());

    setState(() => _isSaving = true);

    try {
      if (widget.isEditing) {
        final item = widget.incidencia!;
        final costo = _costoCtrl.text.trim().isEmpty
            ? null
            : double.tryParse(_costoCtrl.text.trim());
        final prioridad = int.tryParse(_prioridadCtrl.text.trim()) ?? item.prioridad;

        await _apiService.actualizarIncidencia(
          id: item.id,
          tipo: _tipo,
          estado: _estado,
          latitud: lat,
          longitud: lng,
          calle: _calleCtrl.text,
          numero: _numeroCtrl.text,
          cruzamiento1: _cruz1Ctrl.text,
          cruzamiento2: _cruz2Ctrl.text,
          colonia: _coloniaCtrl.text,
          prioridad: prioridad.clamp(0, 100),
          costoEstimado: costo,
          asignadoA: item.asignadoA,
          fotoEvidenciaUrl: item.fotoEvidenciaUrl,
          imageUrl: _imageUrlCtrl.text,
        );

        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Incidencia #${item.id} actualizada en PostgreSQL.',
              style: const TextStyle(fontFamily: 'monospace'),
            ),
            backgroundColor: const Color(0xFF14532D),
          ),
        );
        Navigator.pop(context, true);
      } else {
        String? uid;
        try {
          uid = FirebaseAuth.instance.currentUser?.uid;
        } catch (_) {
          uid = null;
        }

        final dirParts = [
          _calleCtrl.text.trim(),
          if (_numeroCtrl.text.trim().isNotEmpty) '#${_numeroCtrl.text.trim()}',
          if (_cruz1Ctrl.text.trim().isNotEmpty) 'x ${_cruz1Ctrl.text.trim()}',
          if (_cruz2Ctrl.text.trim().isNotEmpty) 'y ${_cruz2Ctrl.text.trim()}',
          if (_coloniaCtrl.text.trim().isNotEmpty) _coloniaCtrl.text.trim(),
        ].where((p) => p.isNotEmpty).join(' ');

        final res = await _apiService.crearReporte(
          tipo: _tipo,
          latitud: lat!,
          longitud: lng!,
          fotoUrl: _imageUrlCtrl.text,
          comentario: _comentarioCtrl.text,
          direccionCapturada: dirParts,
          calle: _calleCtrl.text,
          numero: _numeroCtrl.text,
          cruzamiento1: _cruz1Ctrl.text,
          cruzamiento2: _cruz2Ctrl.text,
          colonia: _coloniaCtrl.text,
          userUid: uid,
        );

        if (!mounted) return;
        final msg = res.fueVinculado
            ? 'Reporte vinculado a incidencia #${res.incidencia.id} (${res.distanciaMetros?.toStringAsFixed(1) ?? '?'} m).'
            : 'Nueva incidencia #${res.incidencia.id} creada correctamente.';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(msg, style: const TextStyle(fontFamily: 'monospace')),
            backgroundColor: const Color(0xFF14532D),
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Error al guardar: $e',
            style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
          ),
          backgroundColor: const Color(0xFF991B1B),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  InputDecoration _decoration(String label, {String? hint}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: const TextStyle(color: _textMuted, fontFamily: 'monospace', fontSize: 12.5),
      hintStyle: const TextStyle(color: Color(0xFF4F7371), fontFamily: 'monospace', fontSize: 12.5),
      errorStyle: const TextStyle(color: _errorRed, fontFamily: 'monospace', fontSize: 11),
      filled: true,
      fillColor: _cardBg,
      isDense: true,
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _borderIdle),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _borderFocus, width: 1.3),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _errorRed),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: _errorRed, width: 1.3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = widget.isEditing
        ? '> Editar #${widget.incidencia!.id}'
        : '> Nuevo reporte';

    return Scaffold(
      backgroundColor: _pondBg,
      appBar: AppBar(
        backgroundColor: const Color(0xFF0A1717),
        foregroundColor: _textLight,
        title: Text(
          title,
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
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Tipo de incidencia
                DropdownButtonFormField<String>(
                  initialValue: _tipo,
                  dropdownColor: _cardBg,
                  style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                  decoration: _decoration('Categoría / Tipo'),
                  items: _tipos
                      .map((t) => DropdownMenuItem(value: t.value, child: Text(t.label)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _tipo = v);
                  },
                ),
                const SizedBox(height: 12),

                // Estado (solo en modo edición)
                if (widget.isEditing) ...[
                  DropdownButtonFormField<String>(
                    initialValue: _estado,
                    dropdownColor: _cardBg,
                    style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                    decoration: _decoration('Estado'),
                    items: _estados
                        .map((e) => DropdownMenuItem(value: e.value, child: Text(e.label)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _estado = v);
                    },
                  ),
                  const SizedBox(height: 12),
                ],

                // Calle y Número
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _calleCtrl,
                        style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                        decoration: _decoration('Calle', hint: 'Calle 60'),
                        validator: (v) =>
                            (v == null || v.trim().isEmpty) ? 'Ingresa la calle' : null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _numeroCtrl,
                        style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                        decoration: _decoration('Número', hint: '485'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Cruzamientos (formato Mérida)
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _cruz1Ctrl,
                        style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                        decoration: _decoration('Cruzamiento 1', hint: '55'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _cruz2Ctrl,
                        style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                        decoration: _decoration('Cruzamiento 2', hint: '57'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Colonia
                TextFormField(
                  controller: _coloniaCtrl,
                  style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                  decoration: _decoration('Colonia', hint: 'Centro'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Ingresa la colonia' : null,
                ),
                const SizedBox(height: 12),

                // Latitud y Longitud
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _latCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                        decoration: _decoration('Latitud', hint: '20.96737'),
                        validator: (v) {
                          final n = double.tryParse(v?.trim() ?? '');
                          if (n == null || n < -90 || n > 90) return 'Latitud inválida';
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _lngCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                        decoration: _decoration('Longitud', hint: '-89.62374'),
                        validator: (v) {
                          final n = double.tryParse(v?.trim() ?? '');
                          if (n == null || n < -180 || n > 180) return 'Longitud inválida';
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Comentario (en creación) o Prioridad/Costo (en edición)
                if (!widget.isEditing) ...[
                  TextFormField(
                    controller: _comentarioCtrl,
                    maxLines: 3,
                    style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                    decoration: _decoration(
                      'Descripción / Comentario',
                      hint: 'Describe la fuga o problema de agua...',
                    ),
                  ),
                  const SizedBox(height: 12),
                ] else ...[
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _prioridadCtrl,
                          keyboardType: TextInputType.number,
                          style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                          decoration: _decoration('Prioridad (0-100)'),
                          validator: (v) {
                            final n = int.tryParse(v?.trim() ?? '');
                            if (n == null || n < 0 || n > 100) return '0 a 100';
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _costoCtrl,
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13.5),
                          decoration: _decoration('Costo est. (MXN)', hint: '2500'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],

                // URL de imagen (Amazon S3 / URL pública)
                TextFormField(
                  controller: _imageUrlCtrl,
                  keyboardType: TextInputType.url,
                  style: const TextStyle(color: _textLight, fontFamily: 'monospace', fontSize: 13),
                  decoration: _decoration(
                    'URL de imagen (S3 / pública)',
                    hint: 'https://...',
                  ),
                  onChanged: (_) => setState(() {}),
                ),

                if (_imageUrlCtrl.text.trim().isNotEmpty) ...[
                  const SizedBox(height: 10),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      height: 120,
                      child: Image.network(
                        _imageUrlCtrl.text.trim(),
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: _cardBg,
                          alignment: Alignment.center,
                          child: const Text(
                            'Vista previa no disponible',
                            style: TextStyle(fontFamily: 'monospace', color: _textMuted, fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 22),

                SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _accentJade,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                        side: const BorderSide(color: _borderFocus, width: 1.2),
                      ),
                    ),
                    onPressed: _isSaving ? null : _onSave,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : Text(
                            widget.isEditing ? 'Guardar cambios' : 'Crear reporte',
                            style: const TextStyle(
                              fontFamily: 'monospace',
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
