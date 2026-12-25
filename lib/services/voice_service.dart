import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart';

class VoiceService {
  final SpeechToText _stt = SpeechToText();
  final FlutterTts _tts = FlutterTts();
  bool _sttReady = false;

  String localeForLang(String langCode) {
    switch (langCode) {
      case 'th':
        return 'th-TH';
      case 'ja':
        return 'ja-JP';
      case 'ko':
        return 'ko-KR';
      default:
        return 'en-US';
    }
  }

  Future<bool> initStt() async {
    if (_sttReady) return true;
    _sttReady = await _stt.initialize();
    return _sttReady;
  }

  Future<void> startListening({
    required String langCode,
    required void Function(String text, bool isFinal) onResult,
  }) async {
    final ok = await initStt();
    if (!ok) return;
    await _stt.listen(
      localeId: localeForLang(langCode),
      onResult: (r) => onResult(r.recognizedWords, r.finalResult),
    );
  }

  Future<void> stopListening() => _stt.stop();
  Future<void> stopTts() => _tts.stop();

  Future<void> speak({required String text, required String langCode}) async {
    await _tts.stop();
    await _tts.setLanguage(localeForLang(langCode));
    await _tts.setSpeechRate(0.45); // ဆရာတစ်ယောက် ရှင်းပြသလို (လိုရင် 0.42 - 0.48 ကြား ညှိပါ)
    await _tts.setPitch(1.02);     // အသံအနေအထား အနည်းငယ် ပြတ်သားစေရန်
    await _tts.speak(text);
  }

  Future<void> dispose() async {
    await _stt.stop();
    await _tts.stop();
  }
}
