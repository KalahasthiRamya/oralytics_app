import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../providers/health_provider.dart';
import '../services/api_service.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class CommunityStoriesScreen extends StatefulWidget {
  const CommunityStoriesScreen({super.key});

  @override
  State<CommunityStoriesScreen> createState() => _CommunityStoriesScreenState();
}

class _CommunityStoriesScreenState extends State<CommunityStoriesScreen> {
  List<Map<String, dynamic>> _stories = [];
  bool _isLoading = true;
  
  String get _baseUrl => '${ApiService.candidateBaseUrls.first}/community';

  @override
  void initState() {
    super.initState();
    _fetchStories();
  }

  Future<void> _fetchStories() async {
    try {
      final response = await http.get(Uri.parse('$_baseUrl/stories')).timeout(const Duration(seconds: 3));
      if (response.statusCode == 200) {
        final List<dynamic> data = json.decode(response.body);
        setState(() {
          _stories = data.map((e) => e as Map<String, dynamic>).toList();
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint("Error fetching stories: $e");
      setState(() => _isLoading = false);
    }
  }

  Future<void> _toggleLike(int index) async {
    final story = _stories[index];
    final bool isLiked = story['isLiked'];
    final int id = story['id'];
    
    setState(() {
      if (isLiked) {
        _stories[index]['likes']--;
        _stories[index]['isLiked'] = false;
      } else {
        _stories[index]['likes']++;
        _stories[index]['isLiked'] = true;
      }
    });

    try {
      await http.post(
        Uri.parse('$_baseUrl/stories/$id/like'),
        headers: {'Content-Type': 'application/json'},
        body: json.encode({
          'isLiked': _stories[index]['isLiked'],
          'likes': _stories[index]['likes'],
        }),
      ).timeout(const Duration(seconds: 3));
    } catch (e) {
      debugPrint("Error toggling like: $e");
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
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
            left: 24,
            right: 24,
            top: 32,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Share Your Journey', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text('Inspire others by sharing your story.', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 24),
              TextField(
                controller: controller,
                maxLines: 5,
                maxLength: 250,
                decoration: InputDecoration(
                  hintText: 'Type your story here...',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                  filled: true,
                  fillColor: theme.colorScheme.surface,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () async {
                  if (controller.text.trim().isEmpty) return;
                  
                  final newStory = {
                    'name': user.name,
                    'milestone': 'Smoke-free for ${health.smokeFreeDays} days',
                    'story': controller.text.trim(),
                  };
                  
                  Navigator.of(context).pop();
                  
                  try {
                    final response = await http.post(
                      Uri.parse('$_baseUrl/stories'),
                      headers: {'Content-Type': 'application/json'},
                      body: json.encode(newStory),
                    ).timeout(const Duration(seconds: 3));
                    
                    if (response.statusCode == 200) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Your story has been published!')),
                      );
                      _fetchStories(); // refresh
                    }
                  } catch (e) {
                    debugPrint("Error posting story: $e");
                  }
                },
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Publish Story', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ),
              const SizedBox(height: 32),
            ],
          ),
        );
      }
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
        itemCount: _stories.length + 1,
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
                  'Read how others have successfully quit smoking and improved their oral health.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),
              ],
            );
          }
          
          final storyIndex = index - 1;
          final storyData = _stories[storyIndex];
          
          return Padding(
            padding: const EdgeInsets.only(bottom: 16.0),
            child: _buildStoryCard(
              theme,
              storyData['name'],
              storyData['milestone'],
              storyData['story'],
              storyData['likes'],
              storyData['isLiked'] ?? false,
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

  Widget _buildStoryCard(ThemeData theme, String name, String milestone, String story, int likes, bool isLiked, VoidCallback onLikeToggle) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      elevation: 4,
      shadowColor: Colors.black.withOpacity(0.05),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: theme.colorScheme.secondary.withOpacity(0.2),
                  child: Text(name.isNotEmpty ? name[0] : '?', style: TextStyle(color: theme.colorScheme.secondary, fontWeight: FontWeight.bold)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: theme.textTheme.titleLarge),
                      Text(milestone, style: TextStyle(color: theme.colorScheme.primary, fontWeight: FontWeight.bold, fontSize: 12)),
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
                      color: isLiked ? Colors.red : theme.colorScheme.onSurface.withOpacity(0.5),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('$likes Likes', style: theme.textTheme.bodySmall?.copyWith(
                  color: isLiked ? Colors.red : null,
                  fontWeight: isLiked ? FontWeight.bold : FontWeight.normal,
                )),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
