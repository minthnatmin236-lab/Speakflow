import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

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

typedef ChatMessage = Map<String, String>;

class AiTutorService {
  static const String _envApiKey =
      String.fromEnvironment('GEMINI_API_KEY', defaultValue: '');
  static const String _prefsKey = 'user_gemini_api_key';

  static String _userApiKey = '';

  static Future<void> loadSavedKey() async {
    final prefs = await SharedPreferences.getInstance();
    _userApiKey = (prefs.getString(_prefsKey) ?? '').trim();
  }

  static Future<void> saveUserKey(String key) async {
    final trimmed = key.trim();
    _userApiKey = trimmed;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, trimmed);
  }

  static Future<void> clearUserKey() async {
    _userApiKey = '';
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
  }

  String get _activeKey =>
      _userApiKey.isNotEmpty ? _userApiKey : _envApiKey.trim();

  bool get hasOnlineKey => _activeKey.isNotEmpty;

  String get currentSavedKey => _userApiKey;

  Future<TutorTurn> askTutor({
    required String prompt,
    required String topic,
    required List<ChatMessage> history,
    String langCode = 'en',
  }) async {
    final key = _activeKey;
    if (key.isEmpty) {
      return _offlineFallback(prompt, topic);
    }

    try {
      final recentHistory =
          history.length > 6 ? history.sublist(history.length - 6) : history;
      final contents = <dynamic>[
        ...recentHistory.map(
          (item) => {
            'role': item['role'] == 'user' ? 'user' : 'model',
            'parts': [
              {'text': item['text'] ?? ''}
            ],
          },
        ),
        {
          'role': 'user',
          'parts': [
            {
              'text':
                  'Topic: $topic. Target language code: $langCode. User says: "$prompt". '
                  'Reply naturally as a speaking tutor. '
                  'Return ONLY valid JSON with keys: "reply", "meaning", "correction". '
                  '"meaning" is short Burmese explanation. '
                  '"correction" is grammar fix or "No major issues."',
            }
          ],
        },
      ];


      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$key',
      );

      final response = await http
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': contents,
              'generationConfig': {
                'responseMimeType': 'application/json',
              },
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        return _offlineFallback(prompt, topic);
      }

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final candidates = decoded['candidates'] as List<dynamic>? ?? [];
      if (candidates.isEmpty) {
        return _offlineFallback(prompt, topic);
      }

      final content =
          candidates.first['content'] as Map<String, dynamic>? ?? {};
      final parts = content['parts'] as List<dynamic>? ?? [];
      final rawText =
          parts.isNotEmpty ? (parts.first['text'] as String? ?? '') : '';

      final parsed = jsonDecode(rawText) as Map<String, dynamic>;
      return TutorTurn(
        reply: (parsed['reply'] as String? ?? '').trim().isNotEmpty
            ? (parsed['reply'] as String).trim()
            : 'Nice! Tell me a bit more.',
        meaning: (parsed['meaning'] as String? ?? '').trim(),
        correction: (parsed['correction'] as String? ?? '').trim(),
        isOnline: true,
      );
    } catch (_) {
      return _offlineFallback(prompt, topic);
    }
  }

  TutorTurn _offlineFallback(String prompt, String topic) {
    return TutorTurn(
      reply:
          '[$topic] Good effort! Try saying: "I would like to practice $prompt."',
      meaning: 'Offline fallback mode ဖြင့် ဆက်သွားနေပါသည်။',
      correction:
          'API key ထည့်ပြီး Online mode တွင် grammar အသေးစိတ် ပြင်နိုင်ပါသည်။',
      isOnline: false,
    );
  }
}
