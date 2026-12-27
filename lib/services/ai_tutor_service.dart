import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class AiTutorService {
  static const String _prefsKey = 'speakflow_byok_api_key';
  static const String _groqEndpoint =
      'https://api.groq.com/openai/v1/chat/completions';
  static const String _groqModelsEndpoint =
      'https://api.groq.com/openai/v1/models';

  static const List<String> _preferredModels = [
    'llama-3.3-70b-versatile',
    'llama-3.1-8b-instant',
    'llama3-70b-8192',
    'llama3-8b-8192',
    'gemma2-9b-it',
    'mixtral-8x7b-32768',
  ];

  static String? _cachedKey;
  static List<String> _cachedModelIds = [];
  static String? _cachedModelKey;
  static String? _activeModel;
  static String? _lastError;
  String? get lastError => _lastError;
  
  String get currentSavedKey => _cachedKey ?? '';

  bool get hasOnlineKey => (_cachedKey ?? '').trim().isNotEmpty;

  static Future<String> loadSavedKey() async {
    final prefs = await SharedPreferences.getInstance();
    final value = (prefs.getString(_prefsKey) ?? '').trim();
    if (_cachedKey != value) {
      _clearModelCache();
    }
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
    _clearModelCache();
  }

  static Future<void> clearUserKey() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_prefsKey);
    _cachedKey = '';
    _clearModelCache();
  } static void _clearModelCache() {
    _cachedModelIds = [];
    _cachedModelKey = null;
    _activeModel = null;
    _lastError = null;
  }

  String get providerLabel {
    final key = currentSavedKey.trim();
    if (key.isEmpty) return 'Offline Fallback';
    if (_lastError != null && _lastError!.isNotEmpty) {
      return 'Groq Error (Fallback)';
    }
    if (_activeModel != null && _activeModel!.isNotEmpty) {
      return 'Groq Online (${_activeModel!})';
    }
    return 'Groq Online';
  }


  Future<String> askTutor({
    required String prompt,
    String topic = 'Any Topic',
    String languageCode = 'EN',
    String? langCode,
    List? history,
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
    List? history,
    String systemPrompt =
        'You are a friendly English speaking tutor. Reply concisely, give a brief natural follow-up, and gently note grammar corrections in Burmese when helpful.',
  }) async {
    final key = (await _ensureKey()).trim();
        if (key.isEmpty) {
      _lastError = null;
      return _buildOfflineFallback(
        userMessage: userMessage,
        topic: topic,
        languageCode: languageCode,
        reason: 'Groq API key မရှိသေးပါ — Offline fallback mode နဲ့ ဆက်သွားပါမယ်။',
      );
    }

    try {
      final reply = await _callGroqWithAutoModel(
        apiKey: key,
        userMessage: userMessage,
        topic: topic,
        languageCode: languageCode,
        history: history,
        systemPrompt: systemPrompt,
      );
      _lastError = null;
      return reply;
    } catch (e) {
      _lastError = e.toString();
      return _buildOfflineFallback(
        userMessage: userMessage,
        topic: topic,
        languageCode: languageCode,
        reason: 'Groq error: $e',
      );
    }

  }

  Future<String> _ensureKey() async {
    if (_cachedKey != null) return _cachedKey!;
    return loadSavedKey();
  }

  List _normalizeHistory(List? history) {
    if (history == null || history.isEmpty) return const [];
    final result = [];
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

  Future<List<String>> _fetchAvailableModels(
    String apiKey, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _cachedModelKey == apiKey &&
        _cachedModelIds.isNotEmpty) {
      return _cachedModelIds;
    }

    final uri = Uri.parse(_groqModelsEndpoint);
    final response = await http.get(
      uri,
      headers: {
        'Authorization': 'Bearer $apiKey',
      },
    ).timeout(const Duration(seconds: 20));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        'Groq models HTTP ${response.statusCode}: ${response.body}',
      );
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw Exception('Invalid Groq models JSON payload');
    }

    final data = decoded['data'];
    if (data is! List) {
      throw Exception('Groq models returned empty data');
    }

    final ids = [];
    for (final entry in data) {
      if (entry is Map) {
        final id = (entry['id'] ?? '').toString().trim();
        if (id.isEmpty) continue;
        final lower = id.toLowerCase();
        // Whisper/TTS/guard/embedding မဟုတ်တဲ့ chat model တွေကို ဦးစားပေးစစ်ပါ
        if (lower.contains('whisper') ||
            lower.contains('playai') ||
            lower.contains('tts') ||
            lower.contains('guard') ||
            lower.contains('embed')) {
          continue;
        }
        if (!ids.contains(id)) {
          ids.add(id);
        }
      }
    }

    final ordered = [];
    for (final preferred in _preferredModels) {
      if (ids.contains(preferred) && !ordered.contains(preferred)) {
        ordered.add(preferred);
      }
    }
    for (final id in ids) {
      if (!ordered.contains(id)) {
        ordered.add(id);
      }
    }

    _cachedModelKey = apiKey;
    _cachedModelIds = List<String>.from(ordered);
    return _cachedModelIds;
  }

  bool _isModelNotFoundError(Object error) {
    final text = error.toString().toLowerCase();
    return text.contains('model_not_found') ||
        (text.contains('404') && text.contains('model'));
  }

  Future<String> _callGroqWithAutoModel({
    required String apiKey,
    required String userMessage,
    required String topic,
    required String languageCode,
    List? history,
    required String systemPrompt,
  }) async {
    var models = await _fetchAvailableModels(apiKey);
    if (models.isEmpty) {
      throw Exception('No chat models returned by Groq /models');
    }

    final candidates = [];
    if (_activeModel != null && models.contains(_activeModel)) {
      candidates.add(_activeModel);
    }
    for (final id in models) {
      if (!candidates.contains(id)) {
        candidates.add(id);
      }
    }

    Object? lastError;
    var retriedModelsList = false;

    for (var i = 0; i < candidates.length; i++) {
      final modelId = candidates[i].toString();
      try {
        final content = await _callGroq(
          apiKey: apiKey,
          model: modelId,
          userMessage: userMessage,
          topic: topic,
          languageCode: languageCode,
          history: history,
          systemPrompt: systemPrompt,
        );
        _activeModel = modelId;
        return content;
      } catch (e) {
        lastError = e;
        if (!_isModelNotFoundError(e)) {
          rethrow;
        }

        if (!retriedModelsList && i == candidates.length - 1) {
          retriedModelsList = true;
          models = await _fetchAvailableModels(apiKey, forceRefresh: true);
          for (final id in models) {
            if (!candidates.contains(id)) {
              candidates.add(id);
            }
          }
        }
      }
    }

    throw Exception('All Groq models failed: $lastError');
  }

  Future<String> _callGroq({
    required String apiKey,
    required String model,
    required String userMessage,
    required String topic,
    required String languageCode,
    List? history,
    required String systemPrompt,
  }) async {
    final uri = Uri.parse(_groqEndpoint);
    final normalizedHistory = _normalizeHistory(history);

    final messages = [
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
            'model': model,
            'messages': messages,
            'temperature': 0.7,
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception('Groq HTTP ${response.statusCode}: ${response.body}');
    }

    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw Exception('Invalid Groq JSON payload');
    }

    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) {
      throw Exception('Groq returned empty choices');
    }

    final first = choices.first;
    if (first is! Map) {
      throw Exception('Invalid Groq choice item');
    }

    final message = first['message'];
    if (message is! Map) {
      throw Exception('Invalid Groq message object');
    }

    final content = (message['content']?.toString() ?? '').trim();
    if (content.isEmpty) {
      throw Exception('Groq returned empty content');
    }
    return content;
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
