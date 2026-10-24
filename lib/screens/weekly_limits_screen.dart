import 'package:flutter/material.dart';

class WeeklyLimitsScreen extends StatefulWidget {
  const WeeklyLimitsScreen({super.key});

  @override
  State<WeeklyLimitsScreen> createState() => _WeeklyLimitsScreenState();
}

class _WeeklyLimitsScreenState extends State<WeeklyLimitsScreen> {
  double _weeklyGoal = 2;
  bool _isSaving = false;
  
  Color get _currentRiskColor {
    if (_weeklyGoal <= 4) return Colors.green;
    if (_weeklyGoal <= 10) return Colors.orange;
    return Colors.red;
  }
  
  IconData get _currentRiskIcon {
    if (_weeklyGoal <= 4) return Icons.check_circle;
    if (_weeklyGoal <= 10) return Icons.warning_amber_rounded;
    return Icons.dangerous;
  }
  
  String get _currentRiskMessage {
    if (_weeklyGoal <= 4) return 'Safe Level. Your enamel is protected.';
    if (_weeklyGoal <= 10) return 'Moderate Risk. Consider drinking more water.';
    return 'High Risk. Severe danger of dry mouth and erosion.';
  }

  void _saveGoal() async {
    setState(() => _isSaving = true);
    await Future.delayed(const Duration(milliseconds: 600));
    if (mounted) {
      setState(() => _isSaving = false);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Weekly limit saved successfully!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return TweenAnimationBuilder<Color?>(
      tween: ColorTween(begin: Colors.green.withOpacity(0.1), end: _currentRiskColor.withOpacity(0.1)),
      duration: const Duration(milliseconds: 300),
      builder: (context, bgColor, child) {
        return Scaffold(
          backgroundColor: bgColor,
          appBar: AppBar(
            title: const Text('Weekly Limits Goal'),
            elevation: 0,
            backgroundColor: Colors.transparent,
          ),
          body: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Spacer(),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 400),
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut), 
                    child: child,
                  ),
                  child: Icon(
                    _currentRiskIcon,
                    key: ValueKey<IconData>(_currentRiskIcon),
                    size: 140,
                    color: _currentRiskColor,
                  ),
                ),
                const SizedBox(height: 32),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    '${_weeklyGoal.toInt()} drinks / week',
                    key: ValueKey<int>(_weeklyGoal.toInt()),
                    style: theme.textTheme.displayLarge?.copyWith(
                      color: _currentRiskColor,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    _currentRiskMessage,
                    key: ValueKey<String>(_currentRiskMessage),
                    style: theme.textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 48),
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(begin: Colors.green, end: _currentRiskColor),
                  duration: const Duration(milliseconds: 300),
                  builder: (context, sliderColor, child) {
                    return SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        activeTrackColor: sliderColor,
                        inactiveTrackColor: sliderColor?.withOpacity(0.2),
                        thumbColor: sliderColor,
                        trackHeight: 12.0,
                        thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 16.0),
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 32.0),
                      ),
                      child: Slider(
                        value: _weeklyGoal,
                        min: 0,
                        max: 20,
                        divisions: 20,
                        onChanged: (val) => setState(() => _weeklyGoal = val),
                      ),
                    );
                  }
                ),
                const Spacer(),
                GestureDetector(
                  onTap: _isSaving ? null : _saveGoal,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: 60,
                    decoration: BoxDecoration(
                      color: _isSaving ? Colors.grey : _currentRiskColor,
                      borderRadius: BorderRadius.circular(30),
                      boxShadow: [
                        if (!_isSaving)
                          BoxShadow(color: _currentRiskColor.withOpacity(0.4), blurRadius: 12, spreadRadius: 2),
                      ],
                    ),
                    child: Center(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: _isSaving
                            ? const SizedBox(
                                height: 24, 
                                width: 24, 
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3)
                              )
                            : const Text(
                                'Save Goal',
                                style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        );
      }
    );
  }
}
