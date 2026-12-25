import 'package:flutter/material.dart';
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
  final TextEditingController _msgController = TextEditingController();

  int _tabIndex = 0;
  String _selectedLang = 'en';
  String _currentScenario = 'Cafe Ordering';
  int _turnIndex = 0;
  int _remainingQuota = 8;
  int _totalQuota = 10;
  int _cardIndex = 0;
  bool _showBack = false;
  bool _isListening = false;
  bool _autoTts = true;

  final List<DialogueMap> _cards = [
    {'front': 'Could I get an iced latte?', 'back': 'အအေးလတ်တေး တစ်ခွက်လောက် ရနိုင်မလား။'},
    {'front': 'Nice to meet you.', 'back': 'တွေ့ရတာ ဝမ်းသာပါတယ်။'},
  ];

  final List<DialogueMap> _messages = [
    {
      'role': 'ai',
      'text': 'Welcome! What would you like to drink today?',
      'meaning': 'ကြိုဆိုပါတယ်! ဒီနေ့ ဘာသောက်ချင်ပါသလဲ။',
    },
  ];

  static const Map<String, List<DialogueMap>> _scenarioFlows = {
    'Cafe Ordering': [
      {
        'text': 'Great! Would you like that hot or iced?',
        'meaning': 'ကောင်းပါပြီ! အပူသောက်မလား အအေးသောက်မလား။',
        'correction': '“Can I have...” လို့ သုံးရင် ပိုယဉ်ကျေးပါတယ်။',
      },
      {
        'text': 'Sure, what size would you like — small, medium, or large?',
        'meaning': 'ရပါတယ်၊ ဘယ်အရွယ်အစား ယူမလဲ — အသေး၊ အလတ်၊ ဒါမှမဟုတ် အကြီးလား။',
        'correction': '“A medium iced latte, please.” လို့ ဖြေနိုင်ပါတယ်။',
      },
      {
        'text': 'That will be \$4.50. Would you like to pay by card or cash?',
        'meaning': '\$4.50 ကျပါမယ်။ ကတ်နဲ့ ရှင်းမလား၊ ငွေသားနဲ့ ရှင်းမလား။',
        'correction': 'စျေးမေးချင်ရင် “How much is that?” လို့ သုံးပါ။',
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
    _voice.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _speakSafe(String text) async {
    try {
      await _voice.stopTts();
      await _voice.speak(text: text, langCode: _selectedLang);
    } catch (e) {
      _showSnack('TTS error: $e');
    }
  }

  void _openScenario(String title) {
    final cleanTitle = title.replaceFirst(RegExp(r'^[^\s]+\s+'), '');
    final key = _scenarioFlows.containsKey(cleanTitle) ? cleanTitle : 'Cafe Ordering';
    final greeting = '[$key] Welcome! Ready to practice in ${_selectedLang.toUpperCase()}?';
    setState(() {
      _currentScenario = key;
      _turnIndex = 0;
      _messages
        ..clear()
        ..add({
          'role': 'ai',
          'text': greeting,
          'meaning': '[$key] လေ့ကျင့်ဖို့ အဆင်သင့်ပဲလား။',
        });
      _tabIndex = 1;
    });
    if (_autoTts) _speakSafe(greeting);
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
            _msgController.selection = TextSelection.fromPosition(TextPosition(offset: words.length));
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

  DialogueMap _buildNextReply(String userText) {
    final lower = userText.toLowerCase().trim();
    if (lower == 'can i have' || lower == 'i want') {
      return {
        'text': 'Sure! What item would you like to order?',
        'meaning': 'ရပါတယ်! ဘယ်အရာကို မှာချင်တာလဲ။',
        'correction': '“Can I have an iced coffee, please?” လို့ အပြည့်အစုံ ပြောပါ။',
      };
    }

    final flow = _scenarioFlows[_currentScenario] ?? _scenarioFlows['Cafe Ordering']!;
    if (_turnIndex < flow.length) {
      final step = flow[_turnIndex];
      _turnIndex += 1;
      return step;
    }

    return {
      'text': 'Great practice! Want to try another scenario from Home?',
      'meaning': 'ကောင်းကောင်း လေ့ကျင့်နိုင်ခဲ့ပါတယ်! Home က ဇာတ်ညွှန်းသစ် စမ်းမလား။',
      'correction': 'ဝါကျအဆုံးမှာ polite tone နဲ့ အဆုံးသတ်နိုင်ပါတယ်။',
    };
  }

  void _sendReply() {
    final text = _msgController.text.trim();
    if (text.isEmpty) return;
    if (_remainingQuota <= 0) {
      _showSnack('Daily limit reached. Watch an ad in Profile.');
      return;
    }
    final reply = _buildNextReply(text);
    final aiReply = reply['text'] ?? 'Great! Let us continue.';
    setState(() {
      _remainingQuota -= 1;
      _messages.add({'role': 'user', 'text': text});
      _messages.add({
        'role': 'ai',
        'text': aiReply,
        'meaning': reply['meaning'] ?? '',
        'correction': reply['correction'] ?? '',
      });
      _msgController.clear();
    });
    if (_autoTts) _speakSafe(aiReply);
  }

  @override
  Widget build(BuildContext context) {
    final pages = [_buildHomeTab(), _buildChatTab(), _buildFlashcardTab(), _buildProfileTab()];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Speakflow', style: TextStyle(fontWeight: FontWeight.w800)),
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
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Roleplay'),
          NavigationDestination(icon: Icon(Icons.style_outlined), selectedIcon: Icon(Icons.style), label: 'Flashcard'),
          NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    final scenarios = [
      ('💼 Job Interview', 'Introduce yourself & answer HR questions', 'Free'),
      ('☕ Cafe Ordering', 'Order drinks, ask prices & pay', 'Free'),
      ('✈️ Airport & Travel', 'Check-in, boarding gate & immigration', 'Ad Unlock'),
      ('💻 Freelance Client Chat', 'Discuss deadlines & project requirements', 'Free'),
    ];
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        DropdownButtonFormField<String>(
          value: _selectedLang,
          decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Target Language'),
          items: const [
            DropdownMenuItem(value: 'en', child: Text('🇬🇧 English')),
            DropdownMenuItem(value: 'th', child: Text('🇹🇭 Thai')),
            DropdownMenuItem(value: 'ja', child: Text('🇯🇵 Japanese')),
            DropdownMenuItem(value: 'ko', child: Text('🇰🇷 Korean')),
          ],
          onChanged: (v) => setState(() => _selectedLang = v ?? 'en'),
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: const Color(0xFF0F766E), borderRadius: BorderRadius.circular(18)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Ready to speak today?', style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              const Text('Voice roleplay + Burmese meaning + correction.', style: TextStyle(color: Colors.white70)),
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.white, foregroundColor: const Color(0xFF0F766E)),
                onPressed: () => _openScenario('Cafe Ordering'),
                child: const Text('Start Quick AI Chat →'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        ...scenarios.map(
          (s) => Card(
            child: ListTile(
              title: Text(s.$1, style: const TextStyle(fontWeight: FontWeight.bold)),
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
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          color: const Color(0xFFF1F5F9),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_isListening ? '🎙️ Listening...' : 'Voice Ready (${_selectedLang.toUpperCase()})'),
              Row(children: [const Text('Auto TTS'), Switch(value: _autoTts, onChanged: (v) => setState(() => _autoTts = v))]),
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
                alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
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
                          Expanded(child: Text(text, style: TextStyle(color: isUser ? Colors.white : Colors.black87))),
                          if (!isUser)
                            IconButton(
                              icon: const Icon(Icons.volume_up, size: 18, color: Color(0xFF0F766E)),
                              onPressed: () => _speakSafe(text),
                            ),
                        ],
                      ),
                      if (!isUser && meaning.isNotEmpty) Text('🇲🇲 $meaning', style: const TextStyle(fontSize: 12)),
                      if (!isUser && correction.isNotEmpty)
                        Text('✏️ $correction', style: const TextStyle(fontSize: 12, color: Color(0xFF78350F))),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                IconButton.filledTonal(onPressed: _toggleMic, icon: Icon(_isListening ? Icons.stop : Icons.mic)),
                const SizedBox(width: 6),
                Expanded(child: TextField(controller: _msgController, decoration: const InputDecoration(hintText: 'Speak or type...', border: OutlineInputBorder()))),
                const SizedBox(width: 8),
                FilledButton(onPressed: _sendReply, child: const Text('Send')),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildFlashcardTab() {
    final c = _cards[_cardIndex % _cards.length];
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _showBack = !_showBack),
              child: Card(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text(_showBack ? c['back']! : c['front']!, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: OutlinedButton(onPressed: () => setState(() { _cardIndex++; _showBack = false; }), child: const Text('Hard'))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton(onPressed: () => setState(() { _cardIndex++; _showBack = false; }), child: const Text('Good'))),
              const SizedBox(width: 8),
              Expanded(child: FilledButton(onPressed: () => setState(() { _cardIndex++; _showBack = false; }), child: const Text('Easy'))),
            ],
          ),
        ],
      ),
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
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
                    onPressed: () => setState(() { _remainingQuota += 5; _totalQuota += 5; }),
                    child: const Text('▶ Watch Rewarded Ad (+5 Replies)'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
