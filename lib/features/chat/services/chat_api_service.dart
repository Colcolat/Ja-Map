import 'dart:convert';
import 'package:http/http.dart' as http;
import '../../../core/config/api_config.dart';

class ChatTurn {
  final String role; // 'user' | 'assistant'
  final String content;
  final bool degraded;
  final String? model;
  final int? incidenciasAnalizadas;

  const ChatTurn({
    required this.role,
    required this.content,
    this.degraded = false,
    this.model,
    this.incidenciasAnalizadas,
  });

  Map<String, String> toHistoryJson() => {
        'role': role,
        'content': content,
      };
}

class ChatApiReply {
  final String reply;
  final bool degraded;
  final String model;
  final int incidenciasAnalizadas;

  const ChatApiReply({
    required this.reply,
    required this.degraded,
    required this.model,
    required this.incidenciasAnalizadas,
  });

  factory ChatApiReply.fromJson(Map<String, dynamic> json) {
    return ChatApiReply(
      reply: (json['reply'] ?? '').toString(),
      degraded: json['degraded'] == true,
      model: (json['model'] ?? 'gemini').toString(),
      incidenciasAnalizadas:
          (json['incidenciasAnalizadas'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Cliente HTTP para `POST /api/chat` en Spring Boot (proxy seguro a Gemini).
class ChatApiService {
  final http.Client _client;
  final Duration timeout;

  ChatApiService({
    http.Client? client,
    this.timeout = const Duration(seconds: 25),
  }) : _client = client ?? http.Client();

  Future<ChatApiReply> sendMessage({
    required String message,
    List<ChatTurn> history = const [],
  }) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/chat');
    final response = await _client
        .post(
          uri,
          headers: const {
            'Content-Type': 'application/json',
            'Accept': 'application/json',
          },
          body: jsonEncode({
            'message': message,
            'history': history.map((t) => t.toHistoryJson()).toList(),
          }),
        )
        .timeout(timeout);

    if (response.statusCode != 200) {
      throw Exception('Error del asistente IA (${response.statusCode})');
    }

    final decoded =
        jsonDecode(utf8.decode(response.bodyBytes)) as Map<String, dynamic>;
    return ChatApiReply.fromJson(decoded);
  }
}
