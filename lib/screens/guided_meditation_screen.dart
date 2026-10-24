import 'package:flutter/material.dart';
import 'dart:async';

class GuidedMeditationScreen extends StatefulWidget {
  const GuidedMeditationScreen({super.key});

  @override
  State<GuidedMeditationScreen> createState() => _GuidedMeditationScreenState();
}

class _GuidedMeditationScreenState extends State<GuidedMeditationScreen> with SingleTickerProviderStateMixin {
  late AnimationController _breatheController;
  late Animation<double> _breatheAnimation;
  
  bool _isPlaying = false;
  int _currentSeconds = 0;
  final int _totalSeconds = 600; // 10 minutes
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4), // 4 seconds inhale, 4 seconds exhale
    );
    
    _breatheAnimation = Tween<double>(begin: 1.0, end: 1.3).animate(CurvedAnimation(
      parent: _breatheController,
      curve: Curves.easeInOutSine,
    ));
    
    _breatheController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _breatheController.reverse();
      } else if (status == AnimationStatus.dismissed && _isPlaying) {
        _breatheController.forward();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _breatheController.dispose();
    super.dispose();
  }

  void _togglePlay() {
    setState(() {
      _isPlaying = !_isPlaying;
    });

    if (_isPlaying) {
      _breatheController.forward();
      _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
        setState(() {
          if (_currentSeconds < _totalSeconds) {
            _currentSeconds++;
          } else {
            _togglePlay();
            _currentSeconds = 0;
          }
        });
      });
    } else {
      _timer?.cancel();
      _breatheController.stop();
      _breatheController.animateBack(0.0, duration: const Duration(milliseconds: 500));
    }
  }
  
  void _seek(double value) {
    setState(() {
      _currentSeconds = value.toInt();
    });
  }
  
  void _skip(int seconds) {
    setState(() {
      _currentSeconds = (_currentSeconds + seconds).clamp(0, _totalSeconds);
    });
  }

  String _formatTime(int seconds) {
    final int min = seconds ~/ 60;
    final int sec = seconds % 60;
    return '${min.toString().padLeft(2, '0')}:${sec.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Guided Meditation'),
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Center(
                child: AnimatedBuilder(
                  animation: _breatheAnimation,
                  builder: (context, child) {
                    return Transform.scale(
                      scale: _breatheAnimation.value,
                      child: Container(
                        height: 250,
                        width: 250,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [theme.colorScheme.primary.withOpacity(0.6), theme.colorScheme.secondary.withOpacity(0.6)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: theme.colorScheme.primary.withOpacity(0.3),
                              blurRadius: 40 * _breatheAnimation.value,
                              spreadRadius: 15 * _breatheAnimation.value,
                            )
                          ],
                        ),
                        child: const Center(
                          child: Icon(Icons.self_improvement, size: 100, color: Colors.white),
                        ),
                      ),
                    );
                  }
                ),
              ),
            ),
            
            Text(
              'Urge Surfing Meditation',
              style: theme.textTheme.headlineMedium,
            ),
            const SizedBox(height: 8),
            Text(
              'Urge surfing is a mindfulness technique to ride cravings like a wave. Find a quiet place and focus on the expanding circle.',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            
            const SizedBox(height: 48),
            
            // Progress Slider
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: theme.colorScheme.primary,
                inactiveTrackColor: theme.colorScheme.primary.withOpacity(0.2),
                thumbColor: theme.colorScheme.primary,
                trackHeight: 6.0,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 8.0),
              ),
              child: Slider(
                value: _currentSeconds.toDouble(),
                min: 0,
                max: _totalSeconds.toDouble(),
                onChanged: _seek,
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_formatTime(_currentSeconds), style: theme.textTheme.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                  Text(_formatTime(_totalSeconds), style: theme.textTheme.titleMedium?.copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
                ],
              ),
            ),
            
            const SizedBox(height: 24),
            
            // Media Controls
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton(icon: const Icon(Icons.replay_10, size: 40), onPressed: () => _skip(-10)),
                const SizedBox(width: 24),
                GestureDetector(
                  onTap: _togglePlay,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 400),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: _isPlaying ? theme.colorScheme.secondary : theme.colorScheme.primary,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: (_isPlaying ? theme.colorScheme.secondary : theme.colorScheme.primary).withOpacity(0.4),
                          blurRadius: 16,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut), 
                        child: child
                      ),
                      child: Icon(
                        _isPlaying ? Icons.pause : Icons.play_arrow,
                        key: ValueKey<bool>(_isPlaying),
                        size: 48, 
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 24),
                IconButton(icon: const Icon(Icons.forward_10, size: 40), onPressed: () => _skip(10)),
              ],
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
