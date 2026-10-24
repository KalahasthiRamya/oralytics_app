import 'package:flutter/material.dart';

class MoodTrackingScreen extends StatefulWidget {
  const MoodTrackingScreen({super.key});

  @override
  State<MoodTrackingScreen> createState() => _MoodTrackingScreenState();
}

class _MoodTrackingScreenState extends State<MoodTrackingScreen> {
  double _sliderValue = 2.0; // Starts at 'Okay'

  final List<Map<String, dynamic>> _moods = [
    {'icon': Icons.sentiment_very_dissatisfied, 'label': 'Stressed', 'color': Colors.redAccent},
    {'icon': Icons.sentiment_dissatisfied, 'label': 'Anxious', 'color': Colors.orangeAccent},
    {'icon': Icons.sentiment_neutral, 'label': 'Okay', 'color': Colors.blueGrey},
    {'icon': Icons.sentiment_satisfied, 'label': 'Good', 'color': Colors.lightGreen},
    {'icon': Icons.sentiment_very_satisfied, 'label': 'Great', 'color': Colors.green},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    // Calculate current mood index
    int currentIndex = _sliderValue.round();
    
    // Smooth fluid background color interpolation
    int lowerIndex = _sliderValue.floor();
    int upperIndex = _sliderValue.ceil();
    double percentage = _sliderValue - lowerIndex;
    
    Color lowerColor = _moods[lowerIndex]['color'];
    Color upperColor = _moods[upperIndex]['color'];
    Color interpolatedColor = Color.lerp(lowerColor, upperColor, percentage) ?? Colors.blueGrey;
    
    return Scaffold(
      backgroundColor: interpolatedColor.withOpacity(0.05),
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
                  color: interpolatedColor.withOpacity(0.8),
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
                        child: child
                      );
                    },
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
              
              const SizedBox(height: 64),
              
              // Interactive fluid slider
              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: interpolatedColor,
                  inactiveTrackColor: interpolatedColor.withOpacity(0.2),
                  thumbColor: interpolatedColor,
                  overlayColor: interpolatedColor.withOpacity(0.2),
                  trackHeight: 16.0,
                  thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 20.0),
                  overlayShape: const RoundSliderOverlayShape(overlayRadius: 32.0),
                ),
                child: Slider(
                  value: _sliderValue,
                  min: 0,
                  max: 4,
                  divisions: 100, // 100 divisions makes it feel completely continuous
                  onChanged: (value) {
                    setState(() {
                      _sliderValue = value;
                    });
                  },
                ),
              ),
              
              const SizedBox(height: 48),
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Logged: ${_moods[currentIndex]['label']}'),
                      backgroundColor: interpolatedColor,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: interpolatedColor,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
                child: const Text('Save Entry', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
