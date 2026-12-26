import 'dart:convert';
import 'package:http/http.dart' as http;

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
    required List> history,
    required String userMessage,
  }) async {
    if (!hasOnlineKey) return null;

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$_apiKey',
    );

    final recentTurns = history
        .skip(history.length > 8 ? history.length - 8 : 0)
        .map((m) => '${m['role']}:${m['text']}')
        .join('\n');

    final prompt = '''
You are Speakflow AI Tutor. Language code: "$langCode", topic: "$topic".
Recent chat:
$recentTurns

Learner said: "$userMessage"

Return ONLY valid JSON without markdown:
{
  "reply": "natural conversational response in target language",
  "meaning": "concise Burmese translation",
  "correction": "if learner has grammar/spelling/naturalness mistake, point it out gently in Burmese with a better example; if okay, say 'ကောင်းပါတယ်။ အမှားမရှိပါ။'"
}
''';

    try {
      final res = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt}
                  ]
                }
              ],
              'generationConfig': {'temperature': 0.5},
            }),
          )
          .timeout(const Duration(seconds: 7));

      if (res.statusCode < 200 || res.statusCode >= 300) return null;

      final decoded = jsonDecode(res.body) as Map<String, dynamic>;
      final candidates = decoded['candidates'] as List<dynamic>?;
      final firstCandidate = candidates?.isNotEmpty == true
          ? candidates!.first as Map<String, dynamic>
          : null;
      final content = firstCandidate?['content'] as Map<String, dynamic>?;
      final parts = content?['parts'] as List<dynamic>?;
      final firstPart =
          parts?.isNotEmpty == true ? parts!.first as Map<String, dynamic> : null;
      final rawText = (firstPart?['text'] as String? ?? '').trim();
      if (rawText.isEmpty) return null;

      final cleaned = rawText
          .replaceAll(RegExp(r'^```json\s*', caseSensitive: false), '')
          .replaceAll(RegExp(r'^```\s*', caseSensitive: false), '')
          .replaceAll(RegExp(r'```$'), '')
          .trim();

      final obj = jsonDecode(cleaned) as Map<String, dynamic>;
      return TutorTurn(
        reply: (obj['reply'] as String? ?? 'Let us continue!').trim(),
        meaning: (obj['meaning'] as String? ?? '').trim(),
        correction: (obj['correction'] as String? ?? 'ကောင်းပါတယ်။').trim(),
        isOnline: true,
      );
    } catch (_) {
      return null;
    }
  }
}
