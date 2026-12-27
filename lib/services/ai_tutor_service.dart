import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AiTutorService {
  static const String _prefsKey = 'speakflow_byok_api_key';
  static const String _defaultGroqModel = 'llama-3.3-70b-versatile';
  static const String _defaultGeminiModel = 'gemini-2.0-flash';

  static String? _cachedKey;

  String get currentSavedKey => _cachedKey ?? '';

  bool get hasOnlineKey => (_cachedKey ?? '').trim().isNotEmpty;

  static Future<String> loadSavedKey() async {
    final prefs = await SharedPreferences.getInstance();
    final value = (prefs.getString(_prefsKey) ?? '').trim();
    _cachedKey = value;
    return value;
  }

  static Future<void> saveUserKey(String key) async {
    final trimmed = key.trim();
    final prefs = await SharedPreferences.getInstance();
    if (trimmed.isEmpty) {
      await prefs.remove(_prefsKey);
      _cachedKey = '';
    } else {
      await prefs.setString(_prefsKey, trimmed);
      _cachedKey = trimmed;
    }
  }

  static Future<void> clearUserKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    _cachedKey = '';
  }

  String get providerLabel {
    final key = currentSavedKey.trim();
    if (key.isEmpty) return 'Offline Fallback';
    if (key.startsWith('gsk_')) return 'Groq Online';
    return 'Gemini Online';
  }

  Future<String> askTutor({
    required String prompt,
    String topic = 'Any Topic',
    String languageCode = 'EN',
    String? langCode,
    List<dynamic>? history,
    String systemPrompt =
        'You are a friendly English speaking tutor. Reply concisely, give a brief natural follow-up, and gently note grammar corrections in Burmese when helpful.',
  }) {
    final resolvedLang = (langCode ?? languageCode).trim();
    return generateReply(
      userMessage: prompt,
      topic: topic,
      languageCode: resolvedLang.isEmpty ? 'EN' : resolvedLang,
      history: history,
      systemPrompt: systemPrompt,
    );
  }

  Future<String> generateReply({
    required String userMessage,
    String topic = 'Any Topic',
    String languageCode = 'EN',
    List<dynamic>? history,
    String systemPrompt =
        'You are a friendly English speaking tutor. Reply concisely, give a brief natural follow-up, and gently note grammar corrections in Burmese when helpful.',
  }) async {
    final key = (await _ensureKey()).trim();
    if (key.isEmpty) {
      return _buildOfflineFallback(
        userMessage: userMessage,
        topic: topic,
        languageCode: languageCode,
        reason: 'API key မရှိသေးပါ — Offline fallback mode နဲ့ ဆက်သွားပါမယ်။',
      );
    }

    try {
      if (key.startsWith('gsk_')) {
        return await _callGroq(
          apiKey: key,
          userMessage: userMessage,
          topic: topic,
          languageCode: languageCode,
          history: history,
          systemPrompt: systemPrompt,
        );
      }
      return await _callGemini(
        apiKey: key,
        userMessage: userMessage,
        topic: topic,
        languageCode: languageCode,
        history: history,
        systemPrompt: systemPrompt,
      );
    } catch (_) {
      return _buildOfflineFallback(
        userMessage: userMessage,
        topic: topic,
        languageCode: languageCode,
        reason:
            'Offline fallback mode ဖြင့် ဆက်သွားနေပါသည်။ API key သို့မဟုတ် network ကို စစ်ဆေးပါ။',
      );
    }
  }

  Future<String> _ensureKey() async {
    if (_cachedKey != null) return _cachedKey!;
    return loadSavedKey();
  }

  List> _normalizeHistory(List<dynamic>? history) {
    if (history == null || history.isEmpty) return const [];
    final result = >[];
    for (final item in history) {
      if (item is Map) {
        final rawRole =
            (item['role'] ?? item['sender'] ?? '').toString().toLowerCase();
        final text =
            (item['content'] ?? item['text'] ?? item['message'] ?? '')
                .toString()
                .trim();
        if (text.isEmpty) continue;
        final role = (rawRole == 'assistant' ||
                rawRole == 'ai' ||
                rawRole == 'model' ||
                rawRole == 'bot')
            ? 'assistant'
            : 'user';
        result.add({'role': role, 'content': text});
      }
    }
    return result.length > 10 ? result.sublist(result.length - 10) : result;
  }

  Future<String> _callGroq({
    required String apiKey,
    required String userMessage,
    required String topic,
    required String languageCode,
    List<dynamic>? history,
    required String systemPrompt,
  }) async {
    final uri = Uri.parse('https://api.groq.com/openai/v1/chat/completions');
    final normalizedHistory = _normalizeHistory(history);

    final messages = >[
      {
        'role': 'system',
        'content': '$systemPrompt Topic: $topic. Language: $languageCode.',
      },
      ...normalizedHistory,
      {'role': 'user', 'content': userMessage},
    ];

    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $apiKey',
          },
          body: jsonEncode({
            'model': _defaultGroqModel,
            'messages': messages,
            'temperature': 0.7,
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Groq HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid Groq JSON payload');
    }

    final choices = decoded['choices'];
    if (choices is! List<dynamic> || choices.isEmpty) {
      throw Exception('Groq returned empty choices');
    }

    final first = choices.first;
    if (first is! Map<String, dynamic>) {
      throw Exception('Invalid Groq choice item');
    }

    final message = first['message'];
    if (message is! Map<String, dynamic>) {
      throw Exception('Invalid Groq message object');
    }

    final content = (message['content'] as String? ?? '').trim();
    if (content.isEmpty) {
      throw Exception('Groq returned empty content');
    }
    return content;
  }

  Future<String> _callGemini({
    required String apiKey,
    required String userMessage,
    required String topic,
    required String languageCode,
    List<dynamic>? history,
    required String systemPrompt,
  }) async {
    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/$_defaultGeminiModel:generateContent?key=$apiKey',
    );

    final contents = >[
      for (final msg in _normalizeHistory(history))
        {
          'role': msg['role'] == 'assistant' ? 'model' : 'user',
          'parts': [
            {'text': msg['content']},
          ],
        },
      {
        'role': 'user',
        'parts': [
          {'text': userMessage},
        ],
      },
    ];

    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'systemInstruction': {
              'parts': [
                {
                  'text':
                      '$systemPrompt Topic: $topic. Language: $languageCode.',
                },
              ],
            },
            'contents': contents,
            'generationConfig': {'temperature': 0.7},
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Gemini HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map<String, dynamic>) {
      throw Exception('Invalid Gemini JSON payload');
    }

    final candidates = decoded['candidates'];
    if (candidates is! List<dynamic> || candidates.isEmpty) {
      throw Exception('Gemini returned empty candidates');
    }

    final first = candidates.first;
    if (first is! Map<String, dynamic>) {
      throw Exception('Invalid Gemini candidate');
    }

    final content = first['content'];
    if (content is! Map<String, dynamic>) {
      throw Exception('Invalid Gemini content');
    }

    final parts = content['parts'];
    if (parts is! List<dynamic> || parts.isEmpty) {
      throw Exception('Gemini returned empty parts');
    }

    final text = parts
        .whereType>()
        .map((p) => (p['text'] as String? ?? '').trim())
        .where((t) => t.isNotEmpty)
        .join('\n');

    if (text.isEmpty) {
      throw Exception('Gemini returned empty text');
    }
    return text;
  }

  String _buildOfflineFallback({
    required String userMessage,
    required String topic,
    required String languageCode,
    required String reason,
  }) {
    final cleaned = userMessage.trim();
    return '[$topic · $languageCode] Good effort! Try saying: "I would like to practice $cleaned."\n'
        '🇲🇲 $reason';
  }
}
