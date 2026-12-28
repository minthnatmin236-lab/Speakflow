import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/ai_tutor_service.dart';
import 'services/voice_service.dart';


typedef DialogueMap = Map<String, String>;

void main() => runApp(const SpeakflowApp());

class SpeakflowApp extends StatelessWidget {
  const SpeakflowApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Speakflow',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
        useMaterial3: true,
      ),
      home: const SpeakflowShell(),
    );
  }
}

class SpeakflowShell extends StatefulWidget {
  const SpeakflowShell({super.key});

  @override
  State<SpeakflowShell> createState() => _SpeakflowShellState();
}

class _SpeakflowShellState extends State<SpeakflowShell> {
  final VoiceService _voice = VoiceService();
  final AiTutorService _aiTutor = AiTutorService();
  final TextEditingController _msgController = TextEditingController();
  final TextEditingController _topicController =
      TextEditingController(text: 'Any Topic');

  int _tabIndex = 0;
  String _selectedLang = 'en';
  String _currentScenario = 'Cafe Ordering';
  bool _isFreeTutorMode = false;
  bool _isSending = false;
  int _turnIndex = 0;
  int _remainingQuota = 8;
  int _totalQuota = 10;
  int _cardIndex = 0;
  int _masteredCards = 0;
  bool _showBack = false;
  bool _isListening = false;
  bool _autoTts = true;

  final List<DialogueMap> _cards = [
    {
      'front': 'Could I get an iced latte?',
      'back': 'အအေးလတ်တေး တစ်ခွက်လောက် ရနိုင်မလား။',
    },
    {
      'front': 'Nice to meet you.',
      'back': 'တွေ့ရတာ ဝမ်းသာပါတယ်။',
    },
    {
      'front': 'May I see your passport, please?',
      'back': 'နိုင်ငံကူးလက်မှတ် ပြပေးနိုင်မလား။',
    },
    {
      'front': 'Where is boarding gate B12?',
      'back': 'တက်ရမယ့် ဂိတ် B12 က ဘယ်မှာလဲ။',
    },
    {
      'front': 'I have two years of experience.',
      'back': 'ကျွန်တော့်မှာ အတွေ့အကြုံ နှစ်နှစ် ရှိပါတယ်။',
    },
    {
      'front': 'What is your timeline for this project?',
      'back': 'ဒီ project အတွက် ကြာချိန် ဘယ်လောက်လဲ။',
    },
  ];

  final List<DialogueMap> _messages = [
    {
      'role': 'ai',
      'text': 'Welcome! What would you like to drink today?',
      'meaning': 'ကြိုဆိုပါတယ်! ဒီနေ့ ဘာသောက်ချင်ပါသလဲ။',
      'correction': 'အဆင်သင့်ဖြစ်ရင် စာရိုက် (သို့) mic နှိပ်ပြီး ဖြေပါ။',
    },
  ];

  static const Map<String, List<DialogueMap>> _scenarioFlows = {
    'Cafe Ordering': [
      {
        'text': 'Great! Would you like that hot or iced?',
        'meaning': 'ကောင်းပါပြီ! အပူသောက်မလား အအေးသောက်မလား။',
        'correction': '“Can I have a hot/iced latte, please?” လို့ ဖြေနိုင်ပါတယ်။',
      },
      {
        'text': 'Sure, what size would you like — small, medium, or large?',
        'meaning': 'ရပါတယ်၊ ဘယ်အရွယ်အစား ယူမလဲ — အသေး၊ အလတ်၊ ဒါမှမဟုတ် အကြီးလား။',
        'correction': '“A medium iced latte, please.” လို့ သုံးပါ။',
      },
      {
        'text': 'That will be \$4.50. Would you like to pay by card or cash?',
        'meaning': '\$4.50 ကျပါမယ်။ ကတ်နဲ့ ရှင်းမလား၊ ငွေသားနဲ့ ရှင်းမလား။',
        'correction': '“I will pay by cash, please.” လို့ ဖြေနိုင်ပါတယ်။',
      },
    ],
    'Airport & Travel': [
      {
        'text': 'May I see your passport and flight ticket, please?',
        'meaning': 'နိုင်ငံကူးလက်မှတ်နဲ့ လေယာဉ်လက်မှတ် ပြပေးနိုင်မလား။',
        'correction': '“Here you are.” လို့ ပြောပြီး လက်မှတ်ပေးနိုင်ပါတယ်။',
      },
      {
        'text': 'Are you checking any bags today?',
        'meaning': 'ဒီနေ့ ဝန်စည်စလယ် စစ်ဆေးအပ်နှံစရာ ရှိပါသလား။',
        'correction': '“Just this carry-on bag.” လို့ သုံးနိုင်ပါတယ်။',
      },
      {
        'text': 'Your boarding gate is B12. Boarding starts in 30 minutes.',
        'meaning': 'တက်ရမယ့် ဂိတ်က B12 ပါ။ မိနစ် ၃၀ အတွင်း စတင်ပါမယ်။',
        'correction': '“Thank you for your help.” လို့ ကျေးဇူးတင်နိုင်ပါတယ်။',
      },
    ],
    'Job Interview': [
      {
        'text': 'Tell me a little about yourself and your experience.',
        'meaning': 'ကိုယ့်အကြောင်းနဲ့ အတွေ့အကြုံကို အကျဉ်းချုပ် ပြောပြပါ။',
        'correction': '“I have two years of experience in...” နဲ့ စနိုင်ပါတယ်။',
      },
      {
        'text': 'Why do you want to work with our team?',
        'meaning': 'ကျွန်တော်တို့အဖွဲ့နဲ့ ဘာကြောင့် အလုပ်လုပ်ချင်တာလဲ။',
        'correction': 'ကုမ္ပဏီရဲ့ project သို့မဟုတ် mission ကို ထည့်ပြောပါ။',
      },
    ],
    'Freelance Client Chat': [
      {
        'text': 'What is your estimated timeline for this project?',
        'meaning': 'ဒီ project အတွက် ခန့်မှန်းကြာချိန် ဘယ်လောက်လဲ။',
        'correction': '“It will take about one week.” လို့ ဖြေနိုင်ပါတယ်။',
      },
      {
        'text': 'Does that include one round of revisions?',
        'meaning': 'အဲဒီထဲမှာ ပြန်လည်ပြင်ဆင်ခွင့် တစ်ကြိမ် ပါဝင်ပါသလား။',
        'correction': '“Yes, two revisions are included.” လို့ ရှင်းပြနိုင်ပါတယ်။',
      },
    ],
  };

  @override
  void dispose() {
    _msgController.dispose();
    _topicController.dispose();
    _voice.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _speakSafe(String text) async {
    try {
      await _voice.stopTts();
      await _voice.speak(text: text, langCode: _selectedLang);
    } catch (e) {
      _showSnack('TTS error: $e');
    }
  }

  void _startQuickAiChat() {
    final topic = _topicController.text.trim().isEmpty
        ? 'Any Topic'
        : _topicController.text.trim();
    final greeting =
        '[AI Tutor · $topic] Ask me anything or pick any topic to practice!';
    setState(() {
      _isFreeTutorMode = true;
      _currentScenario = topic;
      _turnIndex = 0;
      _messages
        ..clear()
        ..add({
          'role': 'ai',
          'text': greeting,
          'meaning':
              'ဘယ်အကြောင်းအရာမဆို စကားပြောလေ့ကျင့်နိုင်ပါတယ်။ အမှားပါရင် ထောက်ပြပေးပါမယ်။',
          'correction': _aiTutor.hasOnlineKey
              ? 'Online AI Tutor အသင့်ရှိပါတယ်။'
              : 'API key မရှိသေးပါ — Offline fallback mode နဲ့ ဆက်သွားပါမယ်။',
        });
      _tabIndex = 1;
    });
    if (_autoTts) _speakSafe(greeting);
  }

  void _openScenario(String title) {
    final cleanTitle = title.replaceFirst(RegExp(r'^[^\s]+\s+'), '');
    final key =
        _scenarioFlows.containsKey(cleanTitle) ? cleanTitle : 'Cafe Ordering';
    final greeting =
        '[$key] Offline Roleplay ready. Answer in ${_selectedLang.toUpperCase()}.';
    setState(() {
      _isFreeTutorMode = false;
      _currentScenario = key;
      _turnIndex = 0;
      _messages
        ..clear()
        ..add({
          'role': 'ai',
          'text': greeting,
          'meaning': '[$key] App ထဲက မေးခွန်းများအတိုင်း မေးဖြေလုပ်ပါမယ်။',
          'correction': 'အဖြေမှားရင် ဒီနေရာမှာ ထောက်ပြပေးပါမယ်။',
        });
      _tabIndex = 1;
    });
    if (_autoTts) _speakSafe(greeting);
  }

  String _evaluateAnswer(String userText) {
    final trimmed = userText.trim();
    final lower = trimmed.toLowerCase();
    final words =
        lower.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

    if (lower.contains('thanks you') || lower.contains('thank you so muchh')) {
      return '❌ Grammar: “thanks you” မဟုတ်ဘဲ “Thank you” လို့ သုံးပါ။';
    }
    if (lower.contains('i am agree') || lower.contains('i am disagree')) {
      return '❌ Grammar: “I agree” / “I disagree” လို့ သုံးပါ။';
    }
    if (lower == 'yes' || lower == 'no') {
      return '⚠️ တိုလွန်းပါတယ်: “Yes, I can...” ဒါမှမဟုတ် အကြောင်းရင်းလေး ထည့်ဖြေပါ။';
    }

    if (!_isFreeTutorMode) {
      const offTopicByScenario = <String, List<String>>{
        'Freelance Client Chat': ['coffee', 'latte', 'iced', 'passport', 'gate'],
        'Airport & Travel': ['coffee', 'latte', 'revision', 'invoice'],
        'Job Interview': ['coffee', 'latte', 'passport', 'boarding'],
        'Cafe Ordering': ['revision', 'deadline', 'passport', 'boarding'],
      };
      final blocked =
          offTopicByScenario[_currentScenario] ?? const <String>[];
      if (blocked.any((bad) => lower.contains(bad))) {
        return '❌ Off-topic: “$trimmed” က $_currentScenario နဲ့ မကိုက်ညီပါ။';
      }
    }

    if (words.length == 1 && RegExp(r'^[a-zA-Z]+$').hasMatch(trimmed)) {
      return '⚠️ Tip: “$trimmed” ထက် “I would say $trimmed.” လို ဝါကျအပြည့်အစုံ ဖြေကြည့်ပါ။';
    }

    if (_isFreeTutorMode) {
      return '✅ ကောင်းပါတယ်။ ဆက်ဆွေးနွေးကြည့်ပါ။';
    }

    final flow =
        _scenarioFlows[_currentScenario] ?? _scenarioFlows['Cafe Ordering']!;
    final idx =
        (_turnIndex == 0 ? 0 : _turnIndex - 1).clamp(0, flow.length - 1);
    return flow[idx]['correction'] ?? '✅ ကောင်းပါတယ်။';
  }

  DialogueMap _buildOfflineScenarioReply(String userText) {
    final flow =
        _scenarioFlows[_currentScenario] ?? _scenarioFlows['Cafe Ordering']!;
    if (_turnIndex < flow.length) {
      final step = flow[_turnIndex];
      _turnIndex += 1;
      return {
        'text': step['text'] ?? '',
        'meaning': step['meaning'] ?? '',
        'correction': _evaluateAnswer(userText),
      };
    }

    final cycleIdx = (_turnIndex - flow.length) % flow.length;
    _turnIndex += 1;
    final base = flow[cycleIdx];
    return {
      'text': 'Follow-up: ${base['text']}',
      'meaning': 'ထပ်မေးခွန်း: ${base['meaning']}',
      'correction': _evaluateAnswer(userText),
    };
  }

  Future<void> _sendReply() async {
    if (_isSending) return;
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    if (_remainingQuota <= 0) {
      _showSnack('Daily limit reached. Watch an ad in Profile.');
      return;
    }

    setState(() {
      _isSending = true;
      _remainingQuota -= 1;
      _messages.add({'role': 'user', 'text': text});
      _msgController.clear();
    });

          DialogueMap reply;
      if (_isFreeTutorMode) {
        final onlineReply = (await _aiTutor.askTutor(
          prompt: text,
          topic: _currentScenario,
          history: _messages,
          langCode: _selectedLang,
        ))
            .trim();

        if (onlineReply.isNotEmpty) {
          reply = {
            'text': onlineReply,
            'meaning': '', 
            'correction': _evaluateAnswer(text),
          };
        } else {
          reply = {
            'text':
                'Offline Tutor: Tell me more about "$text", or ask any question.',
            'meaning': 'Offline ဖြစ်နေလို့ အခြေခံအတိုင်း ဆက်ပြောနေပါတယ်။',
            'correction': _evaluateAnswer(text),
          };
        }
      } else {
        reply = _buildOfflineScenarioReply(text);
      }


    final aiReply = reply['text'] ?? 'Let us continue.';
    if (!mounted) return;
    setState(() {
      _messages.add({
        'role': 'ai',
        'text': aiReply,
        'meaning': reply['meaning'] ?? '',
        'correction': reply['correction'] ?? '',
      });
      _isSending = false;
    });

    if (_autoTts) _speakSafe(aiReply);
  }

  Future<void> _toggleMic() async {
    if (_isListening) {
      await _voice.stopListening();
      setState(() => _isListening = false);
      return;
    }
    try {
      await _voice.stopTts();
      setState(() => _isListening = true);
      await _voice.startListening(
        langCode: _selectedLang,
        onResult: (words, isFinal) {
          if (!mounted) return;
          setState(() {
            _msgController.text = words;
            _msgController.selection = TextSelection.fromPosition(
                TextPosition(offset: words.length));
          });
          if (isFinal) {
            setState(() => _isListening = false);
            if (words.trim().isNotEmpty) _sendReply();
          }
        },
      );
    } catch (e) {
      setState(() => _isListening = false);
      _showSnack('Mic error: $e');
    }
  }

  void _rateFlashcard(String rating) {
    if (_cards.isEmpty) return;
    final idx = _cardIndex % _cards.length;
    final current = _cards[idx];
    setState(() {
      if (rating == 'hard') {
        _cards.removeAt(idx);
        _cards.add(current);
        _cardIndex = idx % _cards.length;
        _showSnack('Hard: ဒီကဒ်ကို နောက်မှ ထပ်လေ့ကျင့်ပါမယ်။');
      } else if (rating == 'good') {
        _cardIndex = (_cardIndex + 1) % _cards.length;
        _showSnack('Good: နောက်ကဒ်ကို ဆက်ကြည့်ပါ။');
      } else {
        _masteredCards += 1;
        _cardIndex = (_cardIndex + 1) % _cards.length;
        _showSnack('Easy: Mastered $_masteredCards cards!');
      }
      _showBack = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
  _buildHomeTab(),
  _buildChatTab(),
  _buildGrammarTab(),
  _buildProfileTab(),
];
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Speakflow',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          const Chip(label: Text('🔥 3')),
          const SizedBox(width: 6),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              backgroundColor: const Color(0xFFFEF3C7),
              label: Text('⚡ $_remainingQuota/$_totalQuota'),
            ),
          ),
        ],
      ),
      body: pages[_tabIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (idx) {
          _voice.stopListening();
          _voice.stopTts();
          setState(() {
            _isListening = false;
            _tabIndex = idx;
          });
        },
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: 'Home'),
          NavigationDestination(
              icon: Icon(Icons.chat_bubble_outline),
              selectedIcon: Icon(Icons.chat_bubble),
              label: 'Roleplay'),
                  NavigationDestination(
          icon: Icon(Icons.menu_book_outlined),
          selectedIcon: Icon(Icons.menu_book),
          label: 'Grammar',
        ),
          
          NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: 'Profile'),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    const scenarios = [
      ('💼 Job Interview', 'Offline Q&A · Introduce yourself & answer HR questions', 'Offline'),
      ('☕ Cafe Ordering', 'Offline Q&A · Order drinks, ask prices & pay', 'Offline'),
      ('✈️ Airport & Travel', 'Offline Q&A · Check-in, boarding gate & immigration', 'Offline'),
      ('💻 Freelance Client Chat', 'Offline Q&A · Discuss deadlines & project requirements', 'Offline'),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          value: _selectedLang,
          decoration: const InputDecoration(
              border: OutlineInputBorder(), labelText: 'Target Language'),
          items: const [
            DropdownMenuItem(value: 'en', child: Text('🇬🇧 English')),
            DropdownMenuItem(value: 'th', child: Text('🇹🇭 Thai')),
            DropdownMenuItem(value: 'ja', child: Text('🇯🇵 Japanese')),
            DropdownMenuItem(value: 'ko', child: Text('🇰🇷 Korean')),
          ],
          onChanged: (v) => setState(() => _selectedLang = v ?? 'en'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _topicController,
          decoration: const InputDecoration(
            border: OutlineInputBorder(),
            labelText: 'Quick AI Chat Topic (Optional)',
            hintText: 'e.g. Travel, Tech Interview, Daily Life',
          ),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              color: const Color(0xFF0F766E),
              borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ready to speak today?',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text(
                  'Online AI Tutor for any topic + gentle error correction.',
                  style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0F766E)),
                onPressed: _startQuickAiChat,
                child: const Text('Start Quick AI Chat →'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...scenarios.map(
          (s) => Card(
            child: ListTile(
              title: Text(s.$1,
                  style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(s.$2),
              trailing: Chip(label: Text(s.$3)),
              onTap: () => _openScenario(s.$1),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildChatTab() {
    final modeLabel = _isFreeTutorMode
        ? (_aiTutor.hasOnlineKey
            ? 'Online AI Tutor'
            : 'Offline Fallback Tutor')
        : 'Offline Scenario: $_currentScenario';
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          color: const Color(0xFFF1F5F9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                  child: Text(_isListening
                      ? '🎙️ Listening...'
                      : '$modeLabel (${_selectedLang.toUpperCase()})')),
              Row(children: [
                const Text('Auto TTS'),
                Switch(
                    value: _autoTts,
                    onChanged: (v) => setState(() => _autoTts = v))
              ]),
            ],
          ),
        ),
                 if (_aiTutor.lastError != null && _aiTutor.lastError!.isNotEmpty)
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                border: Border.all(color: Colors.red.shade300),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Groq Error: ${_aiTutor.lastError}',
                      style: TextStyle(color: Colors.red.shade900, fontSize: 12),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
 Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: _messages.length,
            itemBuilder: (context, i) {
              final m = _messages[i];
              final isUser = m['role'] == 'user';
              final text = m['text'] ?? '';
              final meaning = m['meaning'] ?? '';
              final correction = m['correction'] ?? '';
              return Align(
                alignment:
                    isUser ? Alignment.centerRight : Alignment.centerLeft,
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  constraints: const BoxConstraints(maxWidth: 315),
                  decoration: BoxDecoration(
                    color: isUser ? const Color(0xFF0F766E) : Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: isUser ? null : Border.all(color: Colors.black12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                              child: Text(text,
                                  style: TextStyle(
                                      color: isUser
                                          ? Colors.white
                                          : Colors.black87))),
                          if (!isUser)
                            IconButton(
                              icon: const Icon(Icons.volume_up,
                                  size: 18, color: Color(0xFF0F766E)),
                              onPressed: () => _speakSafe(text),
                            ),
                        ],
                      ),
                      if (!isUser && meaning.isNotEmpty)
                        Text('🇲🇲 $meaning',
                            style: const TextStyle(fontSize: 12)),
                      if (!isUser && correction.isNotEmpty)
                        Text('✏️ $correction',
                            style: const TextStyle(
                                fontSize: 12, color: Color(0xFF78350F))),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_isSending) const LinearProgressIndicator(),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                IconButton.filledTonal(
                    onPressed: _toggleMic,
                    icon: Icon(_isListening ? Icons.stop : Icons.mic)),
                const SizedBox(width: 6),
                Expanded(
                    child: TextField(
                        controller: _msgController,
                        decoration: const InputDecoration(
                            hintText: 'Speak or type...',
                            border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                FilledButton(
                    onPressed: _isSending ? null : _sendReply,
                    child: const Text('Send')),
              ],
            ),
          ),
        ),
      ],
    );
  }

Widget _buildGrammarTab() {
  final mistakes = _messages
      .where(
        (m) =>
            m['role'] == 'ai' &&
            (m['correction'] ?? '').toString().trim().isNotEmpty,
      )
      .toList()
      .reversed
      .toList();

  const rules = [
    (
      '1. Experience & Present Perfect',
      'I have worked in sales for three years.',
      'I am three years experience.',
      'အတွေ့အကြုံကို ပြောတဲ့အခါ "I am..." မသုံးဘဲ Present Perfect (have/has + V3) သို့မဟုတ် "I have X years of experience." ကို သုံးပါ။',
    ),
    (
      '2. Subject-Verb Agreement (Singular)',
      'This quote includes one revision.',
      'This quote include one revision.',
      'Subject က တစ်ခုတည်း (singular) ဖြစ်နေရင် Present Simple မှာ verb နောက် -s/-es ထည့်ရပါတယ်။',
    ),
    (
      '3. Agreeing Correctly',
      'I agree with your suggestion.',
      'I am agree. / I agree to you.',
      'agree က verb ဖြစ်လို့ "am" မထည့်ရပါ။ လူနဲ့ဆို "agree with", အကြံဉာဏ်/အစီအစဉ်နဲ့ဆို "agree with / on" သုံးပါ။',
    ),
    (
      '4. Polite Requests (Could / Would)',
      'Could you clarify what you mean?',
      'What you mean? / Tell me again.',
      'Interview သို့မဟုတ် client chat မှာ ပိုယဉ်ကျေးပြီး သဘာဝကျချင်ရင် "Could you..." သို့မဟုတ် "Would you mind..." နဲ့ စပါ။',
    ),
    (
      '5. Past Actions (Specific Time)',
      'I finished the task yesterday.',
      'I have finished the task yesterday.',
      'yesterday, last week, in 2024 စတဲ့ အချိန်အတိအကျ ပါရင် Present Perfect မသုံးဘဲ Past Simple (V2) ကို သုံးပါ။',
    ),
    (
      '6. Asking for Clarification',
      'Do you mean the final version?',
      'You mean final version?',
      'မေးခွန်းဝါကျ ဖွဲ့တဲ့အခါ auxiliary verb (Do/Does/Did/Can/Is) ကို subject ရှေ့မှာ ထားပါ။',
    ),
    (
      '7. Countable vs Uncountable (Advice/Info)',
      'Could you share some advice?',
      'Could you share an advice? / advices.',
      'advice, information, feedback, equipment တို့က uncountable ဖြစ်လို့ "a/an" သို့မဟုတ် plural "-s" မထည့်ရပါ။',
    ),
    (
      '8. Prepositions of Time (In / On / At)',
      'The meeting is on Monday at 2 PM.',
      'The meeting is in Monday on 2 PM.',
      'ရက် (Monday) အတွက် "on", အချိန်အတိအကျ (2 PM) အတွက် "at", လ/နှစ်/ရာသီ အတွက် "in" သုံးပါ။',
    ),
    (
      '9. Expressing Opinions Naturally',
      'In my opinion, this option is faster.',
      'According to me, this option is faster.',
      'ကိုယ့်အမြင်ကို ပြောတဲ့အခါ "In my opinion," သို့မဟုတ် "I think..." က ပိုသဘာဝကျပါတယ်။',
    ),
    (
      '10. Gerund After Prepositions',
      'I am interested in joining the team.',
      'I am interested in join the team.',
      'in, on, at, about, for စတဲ့ preposition နောက်မှာ verb ထည့်ရင် "-ing" (gerund) ပုံစံ သုံးပါ။',
    ),
    (
      '11. Comparing Two Things',
      'This plan is better than the old one.',
      'This plan is more better than...',
      'better က comparative ဖြစ်ပြီးသားမို့ "more" ထပ်မထည့်ရပါ။',
    ),
    (
      '12. Scope & Deadlines (Will / Going to)',
      'I will send the draft by Friday.',
      'I send the draft until Friday.',
      'နောက်ဆုံးရက်ကို ပြောရင် "until" ထက် "by Friday" (သောကြာနေ့ နောက်ဆုံးထားပြီး) ကို သုံးပါ။',
    ),
  ];

  return ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text(
        'EN Grammar Cheat Sheet',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      ...rules.map(
        (r) => Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        r.$1,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.volume_up),
                      onPressed: () => _speakSafe(r.$2),
                    ),
                  ],
                ),
                Text(
                  '✅ ${r.$2}',
                  style: const TextStyle(
                    color: Color(0xFF0F766E),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '❌ ${r.$3}',
                  style: TextStyle(color: Colors.red.shade700),
                ),
                const SizedBox(height: 6),
                Text(
                  r.$4,
                  style: const TextStyle(fontSize: 13),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () {
                      _msgController.text = r.$2;
                      setState(() => _tabIndex = 1);
                    },
                    child: const Text('Use in Roleplay →'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        'Your Recent Corrections',
        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
      const SizedBox(height: 8),
      if (mistakes.isEmpty)
        const Card(
          child: Padding(
            padding: EdgeInsets.all(14),
            child: Text(
              'Roleplay ထဲမှာ ဖြေကြည့်ပါ — အမှားထောက်ပြချက်တွေ ဒီမှာ ပြန်ပေါ်လာပါမယ်။',
            ),
          ),
        )
      else
        ...mistakes.map(
          (m) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              leading: const Icon(Icons.spellcheck, color: Color(0xFF0F766E)),
              title: Text((m['correction'] ?? '').toString()),
              subtitle: Text(
                (m['text'] ?? '').toString(),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
    ],
  );
}

  Widget _buildProfileTab() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('⚡ Remaining: $_remainingQuota/$_totalQuota'),
                const SizedBox(height: 6),
                Text(_aiTutor.hasOnlineKey
                    ? 'Online AI Key: Configured'
                    : 'Online AI Key: Not set (Offline fallback active)'),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFFF59E0B)),
                    onPressed: () => setState(() {
                      _remainingQuota += 5;
                      _totalQuota += 5;
                    }),
                    child: const Text('▶ Watch Rewarded Ad (+5 Replies)'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        ByokSettingsCard(onChanged: () => setState(() {})),
        ],
      );
    }
  }

  class ByokSettingsCard extends StatefulWidget {
    final VoidCallback? onChanged;
    

  const ByokSettingsCard({super.key, this.onChanged});

  @override
  State<ByokSettingsCard> createState() => _ByokSettingsCardState();
}

class _ByokSettingsCardState extends State<ByokSettingsCard> {
  final AiTutorService _tutor = AiTutorService();
  late final TextEditingController _controller;
  bool _obscure = true;
  String _status = '';

  
    @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: _tutor.currentSavedKey);
    _syncSavedKey();
  }

  Future<void> _syncSavedKey() async {
    final saved = await AiTutorService.loadSavedKey();
    if (!mounted) return;
    setState(() {
      _controller.text = saved;
    });
    widget.onChanged?.call();
  }
  static const String _defaultVideoGuideUrl =
      'https://www.youtube.com/@SpeakflowYouTube';
  static const String _guideUrlPrefKey = 'groq_video_guide_url';

  Future<void> _openVideoGuide() async {
    final prefs = await SharedPreferences.getInstance();
    final savedUrl = (prefs.getString(_guideUrlPrefKey) ?? '').trim();
    final targetUrl = savedUrl.isNotEmpty ? savedUrl : _defaultVideoGuideUrl;

    final uri = Uri.tryParse(targetUrl);
    if (uri != null &&
        await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      return;
    }

    if (!mounted) return;
    setState(() => _status = 'Video Guide link ဖွင့်မရပါ။');
  }


  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    await AiTutorService.saveUserKey(_controller.text);
    if (!mounted) return;
    setState(() => _status = 'API Key သိမ်းဆည်းပြီးပါပြီ။');
    widget.onChanged?.call();
  }

  Future<void> _clear() async {
    await AiTutorService.clearUserKey();
    _controller.clear();
    if (!mounted) return;
    setState(() => _status = 'သိမ်းထားသော Key ကို ဖျက်လိုက်ပါပြီ။');
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final active = _tutor.hasOnlineKey;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              active
                  ? 'BYOK Status: Online Ready'
                  : 'BYOK Status: Offline Fallback',
              style: Theme.of(context).textTheme.titleMedium,
            ),
                      const SizedBox(height: 8),
          const Text('၁။ Groq Console (console.groq.com) တွင် Groq API key ရယူပါ။'),
          const Text('၂။ အောက်က ကွက်ထဲသို့ Groq API key (gsk_...) ကို paste ထည့်ပါ။'),
          const Text('၃။ Save နှိပ်ပြီး Roleplay tab တွင် စပြီး conversation လုပ်နိုင်ပါပြီ။'),
          const SizedBox(height: 12),
          TextField(
            controller: _controller,
            obscureText: _obscure,
            decoration: InputDecoration(
              labelText: 'Groq API Key',
                            border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility : Icons.visibility_off,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              FilledButton(onPressed: _save, child: const Text('Save Key')),
              const SizedBox(width: 8),
              OutlinedButton(onPressed: _clear, child: const Text('Clear')),
            ],
          ),                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _openVideoGuide,
                  icon: const Icon(Icons.play_circle_outline),
                  label: const Text('၄။ API Key ယူရန် Video Guide'),
                ),
                const SizedBox(height: 4),
                InkWell(
                  onTap: _openVideoGuide,
                  child: const Text(
                    'https://www.youtube.com/@SpeakflowYouTube',
                    style: TextStyle(
                      color: Color(0xFF0F766E),
                      decoration: TextDecoration.underline,
                      fontSize: 13,
                    ),
                  ),
                ),

          if (_status.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_status),
          ],
        ],
      ),
    ),
  );
  }
}

