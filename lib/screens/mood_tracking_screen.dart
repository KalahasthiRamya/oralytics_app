import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MoodTrackingScreen extends StatefulWidget {
  final SharedPreferences? prefs;
  final Future<bool> Function(int index, String label, String timestamp)? onSaveOverride;

  const MoodTrackingScreen({
    super.key,
    this.prefs,
    this.onSaveOverride,
  });

  static const String storageKeyLatestIndex = 'oralytics_mood_last_index';
  static const String storageKeyLatestLabel = 'oralytics_mood_last_label';
  static const String storageKeyHistory = 'oralytics_mood_history_v1';

  /// Safely loads the accumulated mood history from SharedPreferences.
  static List<Map<String, dynamic>> loadMoodHistory(SharedPreferences prefs) {
    final String? raw = prefs.getString(storageKeyHistory);
    if (raw == null || raw.trim().isEmpty) {
      return [];
    }
    try {
      final dynamic decoded = jsonDecode(raw);
      if (decoded is List) {
        final List<Map<String, dynamic>> history = [];
        for (final item in decoded) {
          if (item is Map) {
            history.add(Map<String, dynamic>.from(item));
          }
        }
        return history;
      }
    } catch (e) {
      debugPrint('Error parsing mood history: $e');
    }
    return [];
  }

  /// Safely retrieves the latest saved mood index (0 to 4), returning null if none or invalid.
  static int? getSavedMoodIndex(SharedPreferences prefs) {
    if (prefs.containsKey(storageKeyLatestIndex)) {
      final dynamic val = prefs.get(storageKeyLatestIndex);
      if (val is int && val >= 0 && val <= 4) {
        return val;
      }
    }
    return null;
  }

  /// Saves a mood entry to SharedPreferences: updates latest and appends to history.
  static Future<bool> saveMoodEntry(
    SharedPreferences prefs,
    int index,
    String label, {
    String? timestamp,
  }) async {
    try {
      final entryTime = timestamp ?? DateTime.now().toIso8601String();
      final newEntry = {
        'moodIndex': index,
        'label': label,
        'timestamp': entryTime,
      };

      final history = loadMoodHistory(prefs);
      history.add(newEntry);

      final successIndex = await prefs.setInt(storageKeyLatestIndex, index);
      final successLabel = await prefs.setString(storageKeyLatestLabel, label);
      final successHistory = await prefs.setString(storageKeyHistory, jsonEncode(history));

      return successIndex && successLabel && successHistory;
    } catch (e) {
      debugPrint('Error saving mood entry: $e');
      return false;
    }
  }

  @override
  State<MoodTrackingScreen> createState() => _MoodTrackingScreenState();
}

class _MoodTrackingScreenState extends State<MoodTrackingScreen> {
  double _sliderValue = 2.0; // Starts at 'Okay' (index 2)
  bool _isSaving = false;
  SharedPreferences? _prefs;

  final List<Map<String, dynamic>> _moods = [
    {'icon': Icons.sentiment_very_dissatisfied, 'label': 'Stressed', 'color': Colors.redAccent},
    {'icon': Icons.sentiment_dissatisfied, 'label': 'Anxious', 'color': Colors.orangeAccent},
    {'icon': Icons.sentiment_neutral, 'label': 'Okay', 'color': Colors.blueGrey},
    {'icon': Icons.sentiment_satisfied, 'label': 'Good', 'color': Colors.lightGreen},
    {'icon': Icons.sentiment_very_satisfied, 'label': 'Great', 'color': Colors.green},
  ];

  @override
  void initState() {
    super.initState();
    _loadSavedMood();
  }

  Future<void> _loadSavedMood() async {
    try {
      final prefs = widget.prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      final savedIndex = MoodTrackingScreen.getSavedMoodIndex(prefs);
      if (savedIndex != null && mounted) {
        setState(() {
          _sliderValue = savedIndex.toDouble();
        });
      }
    } catch (e) {
      debugPrint('Error loading saved mood: $e');
    }
  }

  Color _getInterpolatedColor(double value) {
    int lowerIndex = value.floor().clamp(0, 4);
    int upperIndex = value.ceil().clamp(0, 4);
    double percentage = value - lowerIndex;

    Color lowerColor = _moods[lowerIndex]['color'];
    Color upperColor = _moods[upperIndex]['color'];
    return Color.lerp(lowerColor, upperColor, percentage) ?? Colors.blueGrey;
  }

  Future<void> _handleSave() async {
    if (_isSaving) return;

    final currentIndex = _sliderValue.round().clamp(0, 4);
    final moodLabel = _moods[currentIndex]['label'] as String;
    final interpolatedColor = _getInterpolatedColor(_sliderValue);

    setState(() {
      _isSaving = true;
    });

    try {
      bool success = false;
      if (widget.onSaveOverride != null) {
        success = await widget.onSaveOverride!(
          currentIndex,
          moodLabel,
          DateTime.now().toIso8601String(),
        );
      } else {
        final prefs = _prefs ?? widget.prefs ?? await SharedPreferences.getInstance();
        _prefs = prefs;
        success = await MoodTrackingScreen.saveMoodEntry(
          prefs,
          currentIndex,
          moodLabel,
        );
      }

      if (!mounted) return;

      if (success) {
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).maybePop();
        messenger.showSnackBar(
          SnackBar(
            content: Text('Logged: $moodLabel'),
            backgroundColor: interpolatedColor,
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Failed to save mood entry. Please try again.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving mood: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    // Calculate current mood index
    int currentIndex = _sliderValue.round().clamp(0, 4);
    Color interpolatedColor = _getInterpolatedColor(_sliderValue);

    return Scaffold(
      backgroundColor: interpolatedColor.withValues(alpha: 0.05),
      appBar: AppBar(
        title: const Text('Mood & Stress Tracker'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'How are you feeling today?',
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: interpolatedColor.withValues(alpha: 0.8),
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Drag the slider to find your mood.',
                style: theme.textTheme.bodyMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 64),

              // Animated massive icon
              Expanded(
                child: Center(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 300),
                    transitionBuilder: (child, animation) {
                      return ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                        child: child,
                      );
                    },
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        key: ValueKey<int>(currentIndex),
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _moods[currentIndex]['icon'],
                            size: 180,
                            color: _moods[currentIndex]['color'],
                          ),
                          const SizedBox(height: 24),
                          Text(
                            _moods[currentIndex]['label'],
                            style: theme.textTheme.displayMedium?.copyWith(
                              color: _moods[currentIndex]['color'],
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 64),

              // Interactive fluid slider
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: interpolatedColor,
                  inactiveTrackColor: interpolatedColor.withValues(alpha: 0.2),
                  thumbColor: interpolatedColor,
                  overlayColor: interpolatedColor.withValues(alpha: 0.2),
                  trackHeight: 16.0,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 20.0),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 32.0),
                ),
                child: Slider(
                  value: _sliderValue,
                  min: 0,
                  max: 4,
                  divisions: 100, // 100 divisions makes it feel continuous
                  onChanged: (value) {
                    setState(() {
                      _sliderValue = value;
                    });
                  },
                ),
              ),

              const SizedBox(height: 48),
              ElevatedButton(
                onPressed: _isSaving ? null : _handleSave,
                style: ElevatedButton.styleFrom(
                  backgroundColor: interpolatedColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: _isSaving
                    ? const SizedBox(
                        height: 22,
                        width: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      )
                    : const Text(
                        'Save Entry',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
