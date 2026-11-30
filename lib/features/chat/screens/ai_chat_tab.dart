import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../../../core/theme/jamap_tokens.dart';
import '../../../core/widgets/water_lottie_indicator.dart';
import '../services/chat_api_service.dart';

/// Pestaña 4 (IA — Ja'Map): Asistente conversacional (+6 pts) conectado a
/// `POST /api/chat` (Gemini + contexto en vivo de AWS RDS) con dictado por voz en español (+3 pts).
class AiChatTab extends StatefulWidget {
  final ChatApiService? chatApiService;
  final JaMapPalette palette;

  const AiChatTab({
    super.key,
    this.chatApiService,
    this.palette = JaMapPalette.dark,
  });

  @override
  State<AiChatTab> createState() => _AiChatTabState();
}

class _AiChatTabState extends State<AiChatTab> {
  static const List<String> _quickPrompts = [
    '¿Cuál es la más urgente?',
    '¿Cuánto cuesta reparar todo?',
    'Resumen por tipo',
    '¿Qué pasa en Centro?',
  ];

  late final ChatApiService _chatService;
  final _inputCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _speech = SpeechToText();

  final List<ChatTurn> _messages = [
    const ChatTurn(
      role: 'assistant',
      content:
          '¡Hola! Soy Ja’Map AI. Estoy conectado en vivo a las incidencias de Mérida en AWS RDS. Pregúntame por texto o voz sobre prioridades, colonias, tipos de fuga o costos estimados.',
      model: 'Ja’Map AI',
    ),
  ];

  bool _sending = false;
  bool _speechInitialized = false;
  bool _isListening = false;
  String? _spanishLocaleId;
  String _liveTranscript = '';
  int? _lastAnalyzedCount;

  @override
  void initState() {
    super.initState();
    _chatService = widget.chatApiService ?? ChatApiService();
  }

  Future<String> _resolveSpanishLocale() async {
    try {
      final locales = await _speech.locales();
      for (final loc in locales) {
        final id = loc.localeId.toLowerCase();
        if (id == 'es_mx' || id == 'es-mx') {
          return loc.localeId;
        }
      }
      for (final loc in locales) {
        if (loc.localeId.toLowerCase().startsWith('es')) {
          return loc.localeId;
        }
      }
    } catch (_) {
      // Fallback directo a es_MX si la consulta de locales falla
    }
    return 'es_MX';
  }

  Future<void> _toggleVoiceInput() async {
    if (_sending) return;

    if (_isListening) {
      await _speech.stop();
      if (!mounted) return;
      final buffered = _inputCtrl.text.trim();
      setState(() {
        _isListening = false;
        _liveTranscript = '';
      });
      if (buffered.isNotEmpty) {
        await _send(buffered);
      }
      return;
    }

    try {
      if (!_speechInitialized) {
        _speechInitialized = await _speech.initialize(
          onStatus: (status) {
            if ((status == 'done' || status == 'notListening') && mounted) {
              setState(() => _isListening = false);
            }
          },
          onError: (_) {
            if (mounted) {
              setState(() {
                _isListening = false;
                _liveTranscript = '';
              });
            }
          },
        );
      }

      if (!_speechInitialized) {
        if (!mounted) return;
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Micrófono o reconocimiento de voz no disponible.',
                style: TextStyle(fontFamily: 'monospace'),
              ),
              backgroundColor: Color(0xFF991B1B),
              behavior: SnackBarBehavior.floating,
            ),
          );
        return;
      }

      _spanishLocaleId ??= await _resolveSpanishLocale();
      if (!mounted) return;
      setState(() {
        _isListening = true;
        _liveTranscript = '';
      });

      await _speech.listen(
        listenOptions: SpeechListenOptions(
          localeId: _spanishLocaleId,
          listenFor: const Duration(seconds: 15),
          pauseFor: const Duration(seconds: 3),
          partialResults: true,
          autoPunctuation: true,
          enableHapticFeedback: true,
          listenMode: ListenMode.dictation,
          cancelOnError: true,
          contextualPhrases: const [
            'Calle 60',
            'Centro',
            'García Ginerés',
            'Francisco de Montejo',
            'Altabrisa',
            'Pensiones',
            'fuga',
            'toma domiciliaria',
            'baja presión',
            'sin servicio',
            'prioridad',
            'costo',
          ],
        ),
        onResult: (result) {
          if (!mounted) return;
          final words = result.recognizedWords.trim();
          _inputCtrl.text = words;
          _inputCtrl.selection = TextSelection.fromPosition(
            TextPosition(offset: words.length),
          );
          setState(() {
            _liveTranscript = words;
            if (result.finalResult) {
              _isListening = false;
            }
          });
          if (result.finalResult && words.isNotEmpty) {
            _liveTranscript = '';
            _send(words);
          }
        },
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _isListening = false;
          _liveTranscript = '';
        });
      }
    }
  }

  Future<void> _cancelVoiceInput() async {
    await _speech.cancel();
    if (!mounted) return;
    setState(() {
      _isListening = false;
      _liveTranscript = '';
    });
  }

  Future<void> _send([String? preset]) async {
    final text = (preset ?? _inputCtrl.text).trim();
    if (text.isEmpty || _sending) return;

    final historySnapshot = _messages
        .skip(1) // omitir saludo inicial sintetico
        .toList();

    _inputCtrl.clear();
    setState(() {
      _messages.add(ChatTurn(role: 'user', content: text));
      _sending = true;
    });
    _scrollToBottom();

    try {
      final result = await _chatService.sendMessage(
        message: text,
        history: historySnapshot,
      );
      if (!mounted) return;
      setState(() {
        _lastAnalyzedCount = result.incidenciasAnalizadas;
        _messages.add(
          ChatTurn(
            role: 'assistant',
            content: result.reply,
            degraded: result.degraded,
            model: result.model,
            incidenciasAnalizadas: result.incidenciasAnalizadas,
          ),
        );
        _sending = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _messages.add(
          const ChatTurn(
            role: 'assistant',
            content:
                'No pude conectar con el servidor de Ja’Map AI. Verifica tu conexión o la URL del servidor en Configuración.',
            degraded: true,
            model: 'offline',
          ),
        );
        _sending = false;
      });
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      _scrollCtrl.animateTo(
        _scrollCtrl.position.maxScrollExtent + 120,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  @override
  void dispose() {
    _speech.stop();
    _inputCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    return Container(
      color: p.surface,
      child: Column(
        children: [
          // Header del asistente (Stitch)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            decoration: BoxDecoration(
              color: p.surfaceOverlay,
              border: Border(
                bottom: BorderSide(color: p.outlineSubtle),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: p.aquaTint,
                        border: Border.all(
                          color: p.aquaAccent.withValues(alpha: 0.7),
                        ),
                      ),
                      child: Icon(
                        Icons.water_drop_rounded,
                        color: p.aquaAccent,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Ja’Map AI',
                            style: TextStyle(
                              color: p.onSurface,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            _lastAnalyzedCount != null
                                ? 'Conectado a $_lastAnalyzedCount incidencias en vivo'
                                : 'Conectado a incidencias en vivo (AWS RDS)',
                            style: TextStyle(
                              fontFamily: 'monospace',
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
                SizedBox(
                  height: 32,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _quickPrompts.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final prompt = _quickPrompts[index];
                      return ActionChip(
                        backgroundColor: p.surfaceContainer,
                        side: BorderSide(color: p.outline),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(999),
                        ),
                        label: Text(
                          prompt,
                          style: TextStyle(
                            color: p.aquaAccent,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        onPressed: _sending ? null : () => _send(prompt),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),

          // Historial de mensajes
          Expanded(
            child: ListView.separated(
              controller: _scrollCtrl,
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              itemCount: _messages.length + (_sending ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                if (_sending && index == _messages.length) {
                  return Align(
                    alignment: Alignment.centerLeft,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: p.surfaceContainer,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: p.outline),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const WaterLottieIndicator(size: 32),
                          const SizedBox(width: 10),
                          Text(
                            'Analizando incidencias...',
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: p.aquaAccent,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final msg = _messages[index];
                final isUser = msg.role == 'user';
                return Align(
                  alignment:
                      isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.of(context).size.width * 0.84,
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(13),
                      decoration: BoxDecoration(
                        color: isUser ? p.primary : p.surfaceContainer,
                        borderRadius: BorderRadius.only(
                          topLeft: const Radius.circular(16),
                          topRight: const Radius.circular(16),
                          bottomLeft: Radius.circular(isUser ? 16 : 4),
                          bottomRight: Radius.circular(isUser ? 4 : 16),
                        ),
                        border: isUser
                            ? null
                            : Border.all(
                                color: p.aquaAccent.withValues(alpha: 0.38),
                              ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isUser) ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  'JA’MAP AI · TELEMETRÍA',
                                  style: TextStyle(
                                    fontFamily: 'monospace',
                                    color: p.aquaAccent,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                if (msg.incidenciasAnalizadas != null)
                                  Text(
                                    '${msg.incidenciasAnalizadas} casos',
                                    style: TextStyle(
                                      fontFamily: 'monospace',
                                      color: p.onSurfaceVariant,
                                      fontSize: 10,
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                          ],
                          if (isUser)
                            Text(
                              msg.content,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13.5,
                                height: 1.4,
                              ),
                            )
                          else
                            _FormattedAiText(
                              text: msg.content,
                              textColor: p.onSurface,
                              accentColor: p.aquaAccent,
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Banner vivo al escuchar dictado por voz en español
          if (_isListening)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: p.aquaTint,
                border: Border(
                  top: BorderSide(color: p.aquaAccent.withValues(alpha: 0.45)),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.graphic_eq_rounded, size: 18, color: p.aquaAccent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _liveTranscript.isNotEmpty
                          ? '"$_liveTranscript"'
                          : 'Escuchando en español (${_spanishLocaleId ?? "es_MX"})...',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        color: p.onSurface,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: _cancelVoiceInput,
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      foregroundColor: p.alertOrange,
                    ),
                    child: const Text(
                      'Cancelar',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // Compositor inferior (Texto + Voz en español + Enviar)
          Container(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
            decoration: BoxDecoration(
              color: p.surfaceOverlay,
              border: Border(
                top: BorderSide(color: p.outline),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputCtrl,
                    style: TextStyle(
                      color: p.onSurface,
                      fontSize: 13.5,
                    ),
                    cursorColor: p.aquaAccent,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                    decoration: InputDecoration(
                      hintText: _isListening
                          ? 'Habla ahora (ej. fuga en Calle 60)...'
                          : 'Pregunta sobre fugas, colonias o costos...',
                      hintStyle: TextStyle(
                        color: _isListening ? p.aquaAccent : p.onSurfaceVariant,
                        fontSize: 13,
                      ),
                      filled: true,
                      fillColor: p.surfaceContainer,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 11),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(
                          color: _isListening ? p.aquaAccent : p.outline,
                        ),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(999),
                        borderSide: BorderSide(color: p.aquaAccent, width: 1.3),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Hablar con Ja’Map AI',
                  style: IconButton.styleFrom(
                    backgroundColor: _isListening ? p.alertOrange : p.aquaTint,
                    foregroundColor: _isListening ? Colors.white : p.aquaAccent,
                    shape: const CircleBorder(),
                    side: BorderSide(
                      color: _isListening
                          ? p.alertOrange
                          : p.aquaAccent.withValues(alpha: 0.75),
                      width: 1.2,
                    ),
                  ),
                  onPressed: _sending ? null : _toggleVoiceInput,
                  icon: Icon(
                    _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 6),
                IconButton.filled(
                  style: IconButton.styleFrom(
                    backgroundColor: p.primary,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _sending ? null : () => _send(),
                  icon: const Icon(Icons.send_rounded, size: 19),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Renderizador ligero de Markdown para respuestas de Gemini:
/// convierte `**negritas**`, `*cursivas*`, `` `codigo` `` y listas `- ` / `* ` en texto rico nativo.
class _FormattedAiText extends StatelessWidget {
  final String text;
  final Color textColor;
  final Color accentColor;

  const _FormattedAiText({
    required this.text,
    required this.textColor,
    required this.accentColor,
  });

  List<InlineSpan> _parseInline(String line, TextStyle baseStyle) {
    final spans = <InlineSpan>[];
    final pattern = RegExp(r'(\*\*[^*]+\*\*|\*[^*]+\*|`[^`]+`)');
    int lastEnd = 0;

    for (final match in pattern.allMatches(line)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(
          text: line.substring(lastEnd, match.start),
          style: baseStyle,
        ));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(TextSpan(
          text: token.substring(2, token.length - 2),
          style: baseStyle.copyWith(
            fontWeight: FontWeight.bold,
            color: accentColor,
          ),
        ));
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: baseStyle.copyWith(
            fontFamily: 'monospace',
            fontWeight: FontWeight.w600,
            color: accentColor,
          ),
        ));
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(TextSpan(
          text: token.substring(1, token.length - 1),
          style: baseStyle.copyWith(fontStyle: FontStyle.italic),
        ));
      }
      lastEnd = match.end;
    }

    if (lastEnd < line.length) {
      spans.add(TextSpan(
        text: line.substring(lastEnd),
        style: baseStyle,
      ));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final baseStyle = TextStyle(
      color: textColor,
      fontSize: 13.5,
      height: 1.45,
    );

    final rawLines = text.split('\n');
    final children = <InlineSpan>[];
    for (int i = 0; i < rawLines.length; i++) {
      var line = rawLines[i];
      if (line.trimLeft().startsWith('- ') ||
          line.trimLeft().startsWith('* ')) {
        final trimmed = line.trimLeft();
        line = '• ${trimmed.substring(2)}';
      }
      children.addAll(_parseInline(line, baseStyle));
      if (i < rawLines.length - 1) {
        children.add(const TextSpan(text: '\n'));
      }
    }

    return Text.rich(TextSpan(children: children));
  }
}
