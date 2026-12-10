import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../providers/user_provider.dart';
import '../providers/health_provider.dart';
import '../services/api_service.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class CommunityStoriesScreen extends StatefulWidget {
  final SharedPreferences? prefs;
  final http.Client? httpClient;

  const CommunityStoriesScreen({
    super.key,
    this.prefs,
    this.httpClient,
  });

  static const String storageKey = 'oralytics_community_stories_v1';

  /// Clearly labeled educational sample journeys used as an offline/default fallback.
  /// These are illustrative peer recovery journeys and are not genuine verified
  /// clinical patient testimonials or guaranteed health outcomes.
  static List<Map<String, dynamic>> get defaultEducationalStories => [
        {
          'id': 'sample_journey_1',
          'name': 'Priya S.',
          'milestone': '45 Days Smoke-Free',
          'story':
              'Replacing morning cigarette triggers with herbal mint tea and deep breathing reduced gum bleeding and noticeably refreshed my breath.',
          'likes': 18,
          'isLiked': false,
          'isEducationalSample': true,
          'isUserCreated': false,
        },
        {
          'id': 'sample_journey_2',
          'name': 'Marcus T.',
          'milestone': '90 Days Smoke-Free',
          'story':
              'Sticking to daily brushing reminders and drinking water whenever cravings struck helped my gums recover natural tone and firmness.',
          'likes': 25,
          'isLiked': false,
          'isEducationalSample': true,
          'isUserCreated': false,
        },
        {
          'id': 'sample_journey_3',
          'name': 'Aisha K.',
          'milestone': '30 Days Tobacco & Alcohol Free',
          'story':
              'Tracking progress each evening helped me stay accountable through tough cravings. Morning dry mouth and enamel discoloration have significantly diminished.',
          'likes': 14,
          'isLiked': false,
          'isEducationalSample': true,
          'isUserCreated': false,
        },
        {
          'id': 'sample_journey_4',
          'name': 'David L.',
          'milestone': '6 Months Smoke-Free',
          'story':
              'Overcoming early cravings was tough, but persistent oral care gave me my smile confidence back. Consistent habits were key.',
          'likes': 32,
          'isLiked': false,
          'isEducationalSample': true,
          'isUserCreated': false,
        },
      ];

  static List<Map<String, dynamic>> loadCachedStories(SharedPreferences prefs) {
    try {
      final raw = prefs.getString(storageKey);
      if (raw != null && raw.isNotEmpty) {
        final dynamic decoded = json.decode(raw);
        if (decoded is List) {
          final List<Map<String, dynamic>> list = [];
          for (final item in decoded) {
            if (item is Map) {
              list.add(Map<String, dynamic>.from(item));
            }
          }
          if (list.isNotEmpty) {
            return list;
          }
        }
      }
    } catch (e) {
      debugPrint("Error parsing cached community stories: $e");
    }
    return [];
  }

  static Future<bool> saveCachedStories(
    SharedPreferences prefs,
    List<Map<String, dynamic>> stories,
  ) async {
    try {
      final jsonStr = json.encode(stories);
      return await prefs.setString(storageKey, jsonStr);
    } catch (e) {
      debugPrint("Error saving community stories to storage: $e");
      return false;
    }
  }

  @override
  State<CommunityStoriesScreen> createState() => _CommunityStoriesScreenState();
}

class _CommunityStoriesScreenState extends State<CommunityStoriesScreen> {
  List<Map<String, dynamic>> _stories = [];
  bool _isLoading = true;
  SharedPreferences? _prefs;

  @override
  void initState() {
    super.initState();
    _fetchStories();
  }

  Future<void> _fetchStories() async {
    SharedPreferences prefs;
    if (widget.prefs != null) {
      prefs = widget.prefs!;
    } else {
      prefs = await SharedPreferences.getInstance();
    }
    _prefs = prefs;

    // Load local cache or fallback samples first to guarantee immediate offline-ready UI
    final cached = CommunityStoriesScreen.loadCachedStories(prefs);
    if (cached.isNotEmpty) {
      if (mounted) {
        setState(() {
          _stories = cached;
          _isLoading = false;
        });
      }
    } else {
      final samples = List<Map<String, dynamic>>.from(
        CommunityStoriesScreen.defaultEducationalStories.map(
          (e) => Map<String, dynamic>.from(e),
        ),
      );
      if (mounted) {
        setState(() {
          _stories = samples;
          _isLoading = false;
        });
      }
      await CommunityStoriesScreen.saveCachedStories(prefs, samples);
    }

    try {
      final remoteStories = await ApiService.fetchCommunityStories(
        httpClient: widget.httpClient,
      );
      if (remoteStories != null && remoteStories.isNotEmpty) {
        final remoteIds = remoteStories
            .map((s) => s['id']?.toString())
            .whereType<String>()
            .toSet();
        // Preserve only unsynced local-only notes not yet on the server
        final unsyncedLocal = _stories
            .where(
              (s) =>
                  s['isUserCreated'] == true &&
                  (s['id']?.toString().startsWith('local_') ?? false) &&
                  !remoteIds.contains(s['id']?.toString()),
            )
            .toList();
        final updated = [...unsyncedLocal, ...remoteStories];
        if (mounted) {
          setState(() {
            _stories = updated;
          });
        }
        await CommunityStoriesScreen.saveCachedStories(prefs, updated);
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _toggleLike(int index) async {
    if (index < 0 || index >= _stories.length) return;

    final story = _stories[index];
    final bool currentLiked = story['isLiked'] == true;
    final int currentLikes = (story['likes'] is int)
        ? (story['likes'] as int)
        : int.tryParse(story['likes']?.toString() ?? '0') ?? 0;

    final bool newLiked = !currentLiked;
    final int newLikes = newLiked
        ? (currentLikes + 1)
        : (currentLikes > 0 ? currentLikes - 1 : 0);

    setState(() {
      _stories[index]['isLiked'] = newLiked;
      _stories[index]['likes'] = newLikes;
    });

    final prefs = _prefs ?? await SharedPreferences.getInstance();
    _prefs = prefs;
    await CommunityStoriesScreen.saveCachedStories(prefs, _stories);

    final storyId = story['id']?.toString() ?? '';
    final bool isServerStory = storyId.isNotEmpty &&
        !storyId.startsWith('local_') &&
        !storyId.startsWith('sample_') &&
        story['isEducationalSample'] != true;

    if (isServerStory) {
      final res = await ApiService.toggleCommunityStoryLike(storyId);
      if (res['success'] == true && res['data'] is Map && mounted) {
        final data = res['data'] as Map;
        final targetIndex = _stories.indexWhere((s) => s['id']?.toString() == storyId);
        if (targetIndex != -1) {
          setState(() {
            if (data['likes'] != null) {
              _stories[targetIndex]['likes'] = (data['likes'] is int)
                  ? data['likes']
                  : int.tryParse(data['likes'].toString()) ?? _stories[targetIndex]['likes'];
            }
            if (data['isLiked'] != null) {
              _stories[targetIndex]['isLiked'] = data['isLiked'] == true;
            }
          });
          await CommunityStoriesScreen.saveCachedStories(prefs, _stories);
        }
      }
    }
  }

  void _showShareStoryModal() {
    final theme = Theme.of(context);
    final user = Provider.of<UserProvider>(context, listen: false);
    final health = Provider.of<HealthProvider>(context, listen: false);
    final controller = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Record Your Journey', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Record personal reflections on your progress. Your notes are saved locally on this device.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              TextField(
                controller: controller,
                maxLines: 5,
                maxLength: 250,
                decoration: InputDecoration(
                  hintText: 'Type your reflection or milestone note here...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () async {
                  final text = controller.text.trim();
                  if (text.isEmpty) return;

                  final userName = user.name.trim().isNotEmpty ? user.name.trim() : 'My Journey Note';
                  final milestone = 'Smoke-free for ${health.smokeFreeDays} days';

                  final scaffoldMessenger = ScaffoldMessenger.of(context);
                  Navigator.of(sheetContext).pop();

                  final apiRes = await ApiService.createCommunityStory(
                    name: userName,
                    milestone: milestone,
                    story: text,
                  );

                  final bool syncedToServer =
                      apiRes['success'] == true && apiRes['story'] is Map<String, dynamic>;

                  final Map<String, dynamic> newStory = syncedToServer
                      ? {
                          ...Map<String, dynamic>.from(apiRes['story'] as Map<String, dynamic>),
                          'isUserCreated': true,
                        }
                      : <String, dynamic>{
                          'id': 'local_${DateTime.now().millisecondsSinceEpoch}',
                          'name': userName,
                          'milestone': milestone,
                          'story': text,
                          'likes': 0,
                          'isLiked': false,
                          'isUserCreated': true,
                          'isEducationalSample': false,
                          'createdAt': DateTime.now().toIso8601String(),
                        };

                  if (mounted) {
                    setState(() {
                      _stories.insert(0, newStory);
                    });
                  }

                  final prefs = _prefs ?? await SharedPreferences.getInstance();
                  _prefs = prefs;
                  await CommunityStoriesScreen.saveCachedStories(prefs, _stories);

                  if (!mounted) return;
                  scaffoldMessenger.showSnackBar(
                    SnackBar(
                      content: Text(
                        syncedToServer
                            ? 'Your story has been shared with the community!'
                            : 'Your journey note has been saved locally on this device.',
                      ),
                      duration: const Duration(seconds: 3),
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Save Note Locally', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 32),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Community Stories'),
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              padding: const EdgeInsets.all(24.0),
              itemCount: _stories.isEmpty ? 2 : _stories.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'You are not alone in this journey.',
                        style: theme.textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Read educational recovery journeys and track your personal milestones.',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.2)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.info_outline, size: 18, color: theme.colorScheme.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Educational sample journeys are illustrative and not clinical guarantees. Your notes are stored locally on this device.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.colorScheme.primary,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  );
                }

                if (_stories.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          Icon(Icons.menu_book_outlined, size: 56, color: theme.colorScheme.outline),
                          const SizedBox(height: 12),
                          Text('No stories available yet.', style: theme.textTheme.titleMedium),
                          const SizedBox(height: 4),
                          Text(
                            'Tap "Share My Story" below to record your own journey locally.',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final storyIndex = index - 1;
                final storyData = _stories[storyIndex];

                return Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: _buildStoryCard(
                    theme,
                    storyData['name']?.toString() ?? 'Anonymous',
                    storyData['milestone']?.toString() ?? '',
                    storyData['story']?.toString() ?? '',
                    (storyData['likes'] is int)
                        ? (storyData['likes'] as int)
                        : int.tryParse(storyData['likes']?.toString() ?? '0') ?? 0,
                    storyData['isLiked'] == true,
                    storyData['isEducationalSample'] == true,
                    storyData['isUserCreated'] == true,
                    () => _toggleLike(storyIndex),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showShareStoryModal,
        backgroundColor: theme.colorScheme.primary,
        icon: const Icon(Icons.edit, color: Colors.white),
        label: const Text('Share My Story', style: TextStyle(color: Colors.white)),
      ),
    );
  }

  Widget _buildStoryCard(
    ThemeData theme,
    String name,
    String milestone,
    String story,
    int likes,
    bool isLiked,
    bool isEducationalSample,
    bool isUserCreated,
    VoidCallback onLikeToggle,
  ) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 4,
      shadowColor: Colors.black.withValues(alpha: 0.05),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: isUserCreated
                      ? Colors.teal.withValues(alpha: 0.2)
                      : theme.colorScheme.secondary.withValues(alpha: 0.2),
                  child: Text(
                    name.isNotEmpty ? name[0] : '?',
                    style: TextStyle(
                      color: isUserCreated ? Colors.teal : theme.colorScheme.secondary,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: theme.textTheme.titleLarge),
                      Text(
                        milestone,
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                if (isUserCreated)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.teal.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bookmark_outline, size: 12, color: Colors.teal),
                        SizedBox(width: 4),
                        Text(
                          'Saved locally',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.teal,
                          ),
                        ),
                      ],
                    ),
                  )
                else if (isEducationalSample)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.secondary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.school_outlined, size: 12, color: theme.colorScheme.secondary),
                        const SizedBox(width: 4),
                        Text(
                          'Educational Sample',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            Text(story, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
            const SizedBox(height: 16),
            Row(
              children: [
                GestureDetector(
                  onTap: onLikeToggle,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                      child: child,
                    ),
                    child: Icon(
                      isLiked ? Icons.favorite : Icons.favorite_border,
                      key: ValueKey<bool>(isLiked),
                      size: 24,
                      color: isLiked ? Colors.red : theme.colorScheme.onSurface.withValues(alpha: 0.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$likes Likes',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: isLiked ? Colors.red : null,
                    fontWeight: isLiked ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
