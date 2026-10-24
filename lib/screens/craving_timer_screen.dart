import 'package:flutter/material.dart';
import 'dart:async';

class CravingTimerScreen extends StatefulWidget {
  const CravingTimerScreen({super.key});

  @override
  State<CravingTimerScreen> createState() => _CravingTimerScreenState();
}

class _CravingTimerScreenState extends State<CravingTimerScreen> with SingleTickerProviderStateMixin {
  late AnimationController _breatheController;
  
  int _secondsLeft = 180; // 3 minutes
  Timer? _timer;
  bool _isActive = false;

  @override
  void initState() {
    super.initState();
    // A full box breathing cycle is 16 seconds (4s inhale, 4s hold, 4s exhale, 4s hold)
    _breatheController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 16),
    );
    _breatheController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        // Loop the breathing cycle endlessly
        _breatheController.forward(from: 0.0);
      }
    });
  }

  void _startTimer() {
    setState(() => _isActive = true);
    _breatheController.forward();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      setState(() {
        if (_secondsLeft > 0) {
          _secondsLeft--;
        } else {
          _stopTimer();
        }
      });
    });
  }

  void _stopTimer() {
    _timer?.cancel();
    _breatheController.stop();
    setState(() => _isActive = false);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _breatheController.dispose();
    super.dispose();
  }
  
  String _getInstruction(double value) {
    if (!_isActive) return 'Ready to breathe?';
    if (value < 0.25) return 'Inhale slowly...';
    if (value < 0.50) return 'Hold your breath...';
    if (value < 0.75) return 'Exhale slowly...';
    return 'Hold...';
  }

  double _getScale(double value) {
    if (!_isActive) return 0.5;
    if (value < 0.25) {
      // 0 to 0.25 maps to 0.5 to 1.0 (Inhale)
      return 0.5 + (value / 0.25) * 0.5;
    } else if (value < 0.50) {
      // Hold full size
      return 1.0;
    } else if (value < 0.75) {
      // 0.5 to 0.75 maps to 1.0 to 0.5 (Exhale)
      return 1.0 - ((value - 0.5) / 0.25) * 0.5;
    } else {
      // Hold small size
      return 0.5;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final minutes = (_secondsLeft / 60).floor();
    final seconds = _secondsLeft % 60;
    
    return Scaffold(
      backgroundColor: theme.colorScheme.primary.withOpacity(0.05),
      appBar: AppBar(
        title: const Text('Craving Delay'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _breatheController,
              builder: (context, child) {
                return Text(
                  _getInstruction(_breatheController.value),
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: theme.colorScheme.primary,
                  ),
                );
              },
            ),
            const SizedBox(height: 64),
            AnimatedBuilder(
              animation: _breatheController,
              builder: (context, child) {
                final scale = _getScale(_breatheController.value);
                return Transform.scale(
                  scale: scale,
                  child: Container(
                    width: 250,
                    height: 250,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: theme.colorScheme.primary.withOpacity(0.2),
                      border: Border.all(color: theme.colorScheme.primary, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withOpacity(0.3 * scale),
                          blurRadius: 30 * scale,
                          spreadRadius: 10 * scale,
                        )
                      ]
                    ),
                    child: Center(
                      child: Transform.scale(
                        // Keep text visually stable despite parent container scaling
                        scale: 1.0 / scale, 
                        child: Text(
                          '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}',
                          style: TextStyle(
                            fontSize: 48,
                            fontWeight: FontWeight.bold,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 64),
            if (!_isActive && _secondsLeft > 0)
              ElevatedButton(
                onPressed: _startTimer,
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16)),
                child: const Text('Start Timer'),
              )
            else if (_isActive)
              ElevatedButton(
                onPressed: _stopTimer,
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
                ),
                child: const Text('Pause'),
              )
            else
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Well Done! Return'),
              ),
            const SizedBox(height: 24),
            if (_isActive)
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('I need help, I can\'t delay'),
              )
          ],
        ),
      ),
    );
  }
}
