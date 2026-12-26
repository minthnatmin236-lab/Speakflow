import 'dart:convert';
import 'package:http/http.dart' as http;

typedef ChatHistory = List>;

class TutorTurn {
  final String reply;
  final String meaning;
  final String correction;
  final bool isOnline;

  const TutorTurn({
    required this.reply,
    required this.meaning,
    required this.correction,
    required this.isOnline,
  });
}

class AiTutorService {
  static const String _apiKey =
      String.fromEnvironment('GEMINI_API_KEY', defaultValue: '');

  bool get hasOnlineKey => _apiKey.trim().isNotEmpty;

  Future<TutorTurn?> askTutor({
    required String langCode,
    required String topic,
    required ChatHistory history,
    required String userMessage,
  }) async {
    if (!hasOnlineKey) return null;

    final startIndex = history.length > 8 ? history.length - 8 : 0;
    final recentHistory = history
        .skip(startIndex)
        .map((m) => '${m['role'] ?? 'user'}:${m['text'] ?? ''}')
        .join('\n');

    final prompt = '''
You are Speakflow AI Tutor. Target language code: $langCode. Topic: $topic.
Recent chat:
$recentHistory

Learner said: "$userMessage"

Reply ONLY with valid JSON (no markdown):
{"reply":"...","meaning":"Myanmar meaning","correction":"short grammar/naturalness tip"}
''';

    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$_apiKey',
      );
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt},
                  ],
                },
              ],
            }),
          )
          .timeout(const Duration(seconds: 15));

      if (res.statusCode != 200) return null;

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = decoded['candidates'] as List<dynamic>?;
      if (candidates == null || candidates.isEmpty) return null;

      final content = candidates.first['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      if (parts == null || parts.isEmpty) return null;

      final rawText = (parts.first['text'] as String? ?? '').trim();
      final cleaned = rawText
          .replaceAll(RegExp(r'^```json\s*', caseSensitive: false), '')
          .replaceAll(RegExp(r'^```\s*', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s*```$'), '')
          .trim();

      final parsed = jsonDecode(cleaned) as Map<String, dynamic>;
      return TutorTurn(
        reply: (parsed['reply'] as String? ?? 'Let us continue.').trim(),
        meaning: (parsed['meaning'] as String? ?? '').trim(),
        correction: (parsed['correction'] as String? ?? '').trim(),
        isOnline: true,
      );
    } catch (_) {
      return null;
    }
  }
}
