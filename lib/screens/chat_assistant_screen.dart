import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/user_provider.dart';
import '../providers/health_provider.dart';
import '../services/api_service.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/responsive_card.dart';

class ChatAssistantScreen extends StatefulWidget {
  final String? initialQuery;
  final SharedPreferences? prefs;
  final Future<List<Map<String, dynamic>>> Function()? fetchRemoteHistory;

  const ChatAssistantScreen({
    super.key,
    this.initialQuery,
    this.prefs,
    this.fetchRemoteHistory,
  });

  static const String storageKey = 'oralytics_ai_chat_history_v2';

  /// Identifies standard placeholder greetings that can be replaced when authentic history arrives.
  static bool isWelcomeGreeting(Map<String, dynamic> msg) {
    if (msg['isUser'] == true) return false;
    final text = (msg['text'] ?? '').toString();
    return text.startsWith('Hello ') &&
        (text.contains('Oralytics AI Dental Assistant') || text.contains('Chat history cleared'));
  }

  /// Converts remote prompt/reply pairs from the backend into chronological user and assistant messages.
  /// Handles missing fields, preserves pairing, and guarantees chronological ordering (oldest first).
  static List<Map<String, dynamic>> convertRemoteHistoryToMessages(
    List<Map<String, dynamic>> remoteHistory,
  ) {
    final List<Map<String, dynamic>> result = [];
    if (remoteHistory.isEmpty) return result;

    // Backend queries `sort({ createdAt: -1 })` (newest first).
    // Sort chronologically ascending by createdAt / loggedAt, or fallback to reversed order.
    final List<Map<String, dynamic>> sortedList = List<Map<String, dynamic>>.from(remoteHistory);
    sortedList.sort((a, b) {
      final aTimeStr = a['createdAt']?.toString() ?? a['loggedAt']?.toString();
      final bTimeStr = b['createdAt']?.toString() ?? b['loggedAt']?.toString();
      if (aTimeStr != null && bTimeStr != null) {
        final aTime = DateTime.tryParse(aTimeStr);
        final bTime = DateTime.tryParse(bTimeStr);
        if (aTime != null && bTime != null) {
          return aTime.compareTo(bTime);
        }
      }
      return 0;
    });

    final iterable = sortedList.every((e) => e['createdAt'] == null && e['loggedAt'] == null)
        ? remoteHistory.reversed
        : sortedList;

    for (final turn in iterable) {
      final prompt = (turn['prompt'] ?? turn['message'] ?? '').toString().trim();
      final reply = (turn['reply'] ?? turn['response'] ?? '').toString().trim();
      final model = (turn['modelUsed'] ?? 'AI Dental Assistant').toString();
      final turnId = (turn['_id'] ?? turn['id'] ?? '').toString();
      final timestamp = turn['createdAt']?.toString() ??
          turn['loggedAt']?.toString() ??
          DateTime.now().toIso8601String();

      if (prompt.isNotEmpty) {
        result.add({
          'isUser': true,
          'text': prompt,
          'timestamp': timestamp,
          if (turnId.isNotEmpty) 'turnId': turnId,
        });
      }

      if (reply.isNotEmpty) {
        result.add({
          'isUser': false,
          'text': reply,
          'model': model,
          'timestamp': timestamp,
          if (turnId.isNotEmpty) 'turnId': turnId,
        });
      }
    }

    return result;
  }

  /// Merges local messages with incoming remote messages without duplicating entries
  /// and without dropping unsynchronized local messages (e.g. offline notes).
  /// Preserves legitimate repeated questions by using turn identifiers and timestamps.
  static List<Map<String, dynamic>> mergeChatMessages(
    List<Map<String, dynamic>> localMessages,
    List<Map<String, dynamic>> remoteMessages,
  ) {
    if (remoteMessages.isEmpty) {
      return List<Map<String, dynamic>>.from(localMessages);
    }

    // Filter out initial placeholder greeting if genuine history is present
    final effectiveLocal = localMessages.where((m) => !isWelcomeGreeting(m)).toList();
    if (effectiveLocal.isEmpty) {
      return List<Map<String, dynamic>>.from(remoteMessages);
    }

    final List<Map<String, dynamic>> merged = List<Map<String, dynamic>>.from(remoteMessages);

    // Identify local messages not represented in remote history (e.g. offline-created turns)
    for (final localMsg in effectiveLocal) {
      final localTurnId = localMsg['turnId']?.toString();
      final localIsUser = localMsg['isUser'] == true;
      final localText = (localMsg['text'] ?? '').toString().trim();
      final localTime = localMsg['timestamp']?.toString() ?? '';

      bool existsInRemote = false;

      if (localTurnId != null && localTurnId.isNotEmpty) {
        existsInRemote = merged.any((r) =>
            r['turnId']?.toString() == localTurnId && r['isUser'] == localIsUser);
      } else if (localTime.isNotEmpty) {
        existsInRemote = merged.any((r) =>
            r['isUser'] == localIsUser &&
            r['text']?.toString().trim() == localText &&
            r['timestamp']?.toString() == localTime);
      }

      if (!existsInRemote) {
        merged.add(Map<String, dynamic>.from(localMsg));
      }
    }

    return merged;
  }

  @override
  State<ChatAssistantScreen> createState() => _ChatAssistantScreenState();
}

class _ChatAssistantScreenState extends State<ChatAssistantScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  bool _isTyping = false;
  SharedPreferences? _prefs;

  final List<Map<String, dynamic>> _messages = [];

  final List<String> _smartReplies = [
    'How can I improve my oral health?',
    'Why is my mouth dry?',
    'How does smoking affect gums?',
    'Help me handle a craving',
    'How to prevent cavities?',
    'What causes tooth sensitivity?',
  ];

  @override
  void initState() {
    super.initState();
    _loadHistoryAndInitialize();
  }

  Future<void> _loadHistoryAndInitialize() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final userName = userProvider.name.split(' ').first;

    final prefs = widget.prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;

    final String? savedJson = prefs.getString(ChatAssistantScreen.storageKey);

    if (savedJson != null && savedJson.isNotEmpty) {
      try {
        final dynamic decoded = jsonDecode(savedJson);
        if (decoded is List) {
          final List<Map<String, dynamic>> loaded = [];
          for (final item in decoded) {
            if (item is Map) {
              loaded.add(Map<String, dynamic>.from(item));
            }
          }
          if (mounted) {
            setState(() {
              _messages.clear();
              _messages.addAll(loaded);
            });
          }
        }
      } catch (e) {
        debugPrint("Error parsing cached AI chat history: $e");
      }
    }

    if (_messages.isEmpty && mounted) {
      setState(() {
        _messages.add({
          'isUser': false,
          'text':
              'Hello $userName! I am Oralytics AI Dental Assistant. Ask me anything about your dental symptoms, oral health, or craving management today!',
          'timestamp': DateTime.now().toIso8601String(),
        });
      });
      _saveHistoryLocal();
    }

    try {
      final fetcher = widget.fetchRemoteHistory ?? ApiService.getAIChatHistory;
      final remoteHistory = await fetcher();

      if (remoteHistory.isNotEmpty && mounted) {
        final converted = ChatAssistantScreen.convertRemoteHistoryToMessages(remoteHistory);
        final merged = ChatAssistantScreen.mergeChatMessages(_messages, converted);

        setState(() {
          _messages.clear();
          _messages.addAll(merged);
        });

        await _saveHistoryLocal();
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint("Notice: Remote chat history synchronization unavailable: $e");
    }

    if (widget.initialQuery != null && widget.initialQuery!.trim().isNotEmpty) {
      Future.delayed(const Duration(milliseconds: 300), () {
        if (mounted) {
          _sendMessage(widget.initialQuery!);
        }
      });
    }
  }

  Future<void> _saveHistoryLocal() async {
    final prefs = _prefs ?? widget.prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.setString(ChatAssistantScreen.storageKey, jsonEncode(_messages));
  }

  Future<void> _clearHistory() async {
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final userName = userProvider.name.split(' ').first;

    final prefs = _prefs ?? widget.prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await prefs.remove(ChatAssistantScreen.storageKey);

    setState(() {
      _messages.clear();
      _messages.add({
        'isUser': false,
        'text': 'Hello $userName! Chat history cleared. How can I assist you today?',
        'timestamp': DateTime.now().toIso8601String(),
      });
    });
    _saveHistoryLocal();
  }

  Future<void> _sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    final userProvider = Provider.of<UserProvider>(context, listen: false);
    final healthProvider = Provider.of<HealthProvider>(context, listen: false);

    final userMsg = {
      'isUser': true,
      'text': text.trim(),
      'timestamp': DateTime.now().toIso8601String(),
    };

    setState(() {
      _messages.add(userMsg);
      _isTyping = true;
    });

    _controller.clear();
    _saveHistoryLocal();
    _scrollToBottom();

    final userContext = {
      'name': userProvider.name,
      'age': userProvider.age,
      'gender': userProvider.gender,
      'oralHealthScore': healthProvider.oralHealthScore,
      'smokeFreeDays': healthProvider.smokeFreeDays,
      'alcoholFreeDays': healthProvider.alcoholFreeDays,
      'hydrationStreak': healthProvider.hydrationStreak,
      'wantsToReduceBleeding': userProvider.wantsToReduceBleeding,
      'wantsToWhitenTeeth': userProvider.wantsToWhitenTeeth,
    };

    try {
      final responseMap = await ApiService.sendAIChatMessage(text, userContext);
      final replyText = (responseMap['reply'] ??
              responseMap['message'] ??
              responseMap['data']?['reply'] ??
              'Maintain daily brushing twice a day for 2 minutes and floss regularly to protect enamel.')
          .toString();

      if (!mounted) return;
      setState(() {
        _isTyping = false;
        _messages.add({
          'isUser': false,
          'text': replyText,
          'model': 'AI Dental Assistant',
          'timestamp': DateTime.now().toIso8601String(),
        });
      });
      _saveHistoryLocal();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isTyping = false;
        _messages.add({
          'isUser': false,
          'text': 'Oralytics AI is temporarily offline. Please check your internet connection.',
          'isError': true,
          'timestamp': DateTime.now().toIso8601String(),
        });
      });
      _saveHistoryLocal();
    }
    _scrollToBottom();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDesktop = ResponsiveLayout.isDesktop(context);
    final healthProvider = context.watch<HealthProvider>();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Row(
              children: [
                Icon(Icons.auto_awesome, color: Color(0xFF14B8A6), size: 20),
                SizedBox(width: 6),
                Text('AI Dental Assistant', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              ],
            ),
            Text(
              'Clinical Intelligence • Server-Side Gemini AI',
              style: TextStyle(fontSize: 11, color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear Chat History',
            onPressed: () {
              showDialog(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Clear Chat History'),
                  content: const Text('Are you sure you want to delete all saved AI conversations?'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _clearHistory();
                      },
                      child: const Text('Clear All'),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      body: Row(
        children: [
          if (isDesktop)
            Container(
              width: 320,
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                border: Border(
                  right: BorderSide(
                    color: theme.dividerColor.withValues(alpha: 0.1),
                    width: 1,
                  ),
                ),
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Health score badge
                  ResponsiveCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        Icon(Icons.health_and_safety, color: theme.colorScheme.primary, size: 28),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Oral Health Index', style: TextStyle(fontSize: 12, color: Colors.grey)),
                            Text(
                              '${healthProvider.oralHealthScore} / 100',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.primary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text('RECOMMENDED TOPICS', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey)),
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView(
                      children: _smartReplies.map((topic) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            onTap: () => _sendMessage(topic),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primary.withValues(alpha: 0.06),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.15)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.forum_outlined, size: 16, color: theme.colorScheme.primary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      topic,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(24.0),
                    itemCount: _messages.length,
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isUser = msg['isUser'] as bool;
                      final isError = msg['isError'] == true;

                      return Align(
                        alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                        child: Container(
                          margin: const EdgeInsets.only(bottom: 16.0),
                          padding: const EdgeInsets.all(20.0),
                          constraints: BoxConstraints(
                            maxWidth: isDesktop ? 700 : MediaQuery.of(context).size.width * 0.85,
                          ),
                          decoration: BoxDecoration(
                            color: isUser
                                ? theme.colorScheme.primary
                                : (isError ? Colors.red.shade50 : theme.colorScheme.surface),
                            borderRadius: BorderRadius.only(
                              topLeft: const Radius.circular(20),
                              topRight: const Radius.circular(20),
                              bottomLeft: Radius.circular(isUser ? 20 : 4),
                              bottomRight: Radius.circular(isUser ? 4 : 20),
                            ),
                            border: isError
                                ? Border.all(color: Colors.red.shade300)
                                : Border.all(color: theme.dividerColor.withValues(alpha: 0.1)),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.04),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              )
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (!isUser) ...[
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.auto_awesome, size: 14, color: Color(0xFF14B8A6)),
                                    const SizedBox(width: 6),
                                    Text(
                                      msg['model'] ?? 'AI Dental Assistant',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF14B8A6)),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                              ],
                              Text(
                                msg['text'],
                                style: TextStyle(
                                  color: isUser ? Colors.white : (isError ? Colors.red.shade900 : theme.textTheme.bodyLarge?.color),
                                  fontSize: 15,
                                  height: 1.5,
                                ),
                              ),
                              if (isError) ...[
                                const SizedBox(height: 10),
                                OutlinedButton.icon(
                                  onPressed: () {
                                    if (_messages.length >= 2) {
                                      final lastUserMsg = _messages[_messages.length - 2]['text'];
                                      _sendMessage(lastUserMsg);
                                    }
                                  },
                                  icon: const Icon(Icons.replay, size: 16),
                                  label: const Text('Try Again'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.red.shade900,
                                    side: BorderSide(color: Colors.red.shade400),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_isTyping)
                  Padding(
                    padding: const EdgeInsets.only(left: 24, bottom: 12),
                    child: Row(
                      children: [
                        const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF14B8A6)),
                        ),
                        const SizedBox(width: 10),
                        Text('Oralytics AI is generating clinical response...', style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF14B8A6))),
                      ],
                    ),
                  ),
                if (!isDesktop)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                    child: Row(
                      children: _smartReplies.map((reply) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ActionChip(
                            label: Text(reply),
                            onPressed: () => _sendMessage(reply),
                            backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.08),
                            side: BorderSide(color: theme.colorScheme.primary.withValues(alpha: 0.2)),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                Container(
                  padding: const EdgeInsets.all(16.0),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surface,
                    border: Border(
                      top: BorderSide(color: theme.dividerColor.withValues(alpha: 0.1)),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _controller,
                          decoration: InputDecoration(
                            hintText: 'Type your dental health question...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          ),
                          onSubmitted: _sendMessage,
                        ),
                      ),
                      const SizedBox(width: 12),
                      IconButton.filled(
                        onPressed: _isTyping ? null : () => _sendMessage(_controller.text),
                        icon: const Icon(Icons.send_rounded),
                        style: IconButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          padding: const EdgeInsets.all(14),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
