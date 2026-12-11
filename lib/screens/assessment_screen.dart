import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/health_provider.dart';
import '../services/api_service.dart';
import 'score_screen.dart';

class AssessmentScreen extends StatefulWidget {
  const AssessmentScreen({super.key});

  @override
  State<AssessmentScreen> createState() => _AssessmentScreenState();
}

class _AssessmentScreenState extends State<AssessmentScreen> with TickerProviderStateMixin {
  final PageController _pageController = PageController();
  int _currentStep = 0;
  final int _totalSteps = 10;

  // Question 1: Smoking Habit
  double _cigarettesPerDay = 5;

  // Question 2: Smoking Triggers
  final Set<String> _selectedTriggers = {'Stress', 'After meals'};
  final List<String> _triggersList = ['Stress', 'Social', 'After meals', 'Anxiety', 'Boredom'];

  // Question 3: Alcohol Consumption & Frequency
  double _drinksPerWeek = 3;
  String _selectedFrequency = 'Weekly';
  final List<String> _frequencyOptions = ['Daily', 'Weekly', 'Weekends Only', 'Occasional'];

  // Question 4: Oral Symptoms
  final Set<String> _selectedSymptoms = {'Dry mouth', 'Bleeding gums'};
  final List<String> _symptomsList = [
    'Bad breath',
    'Dry mouth',
    'Bleeding gums',
    'Tooth sensitivity',
    'Mouth ulcers'
  ];

  // Question 5: Tooth Staining Level
  String _selectedStainLevel = 'Mild Stains';
  final List<Map<String, dynamic>> _stainCards = [
    {'title': 'Pearl White', 'desc': 'No visible discoloration', 'color': Colors.white},
    {'title': 'Mild Stains', 'desc': 'Slight yellowish tint on molars', 'color': Color(0xFFFEF3C7)},
    {'title': 'Moderate Stains', 'desc': 'Noticeable tea/coffee/nicotine stains', 'color': Color(0xFFFDE68A)},
    {'title': 'Deep Stains', 'desc': 'Heavy discoloration & tartar', 'color': Color(0xFFF59E0B)},
  ];

  // Question 6: Oral Hygiene Habits
  String _brushingFrequency = 'Twice Daily';
  bool _usesFloss = true;
  bool _usesMouthwash = false;

  // Question 7: Water Intake
  double _waterLiters = 2.0;

  // Question 8: Sleep Quality
  String _sleepQuality = 'Great (7-8 hrs)';
  final List<Map<String, String>> _sleepOptions = [
    {'emoji': '😴', 'title': 'Great (7-8 hrs)'},
    {'emoji': '😐', 'title': 'Moderate (5-6 hrs)'},
    {'emoji': '🥱', 'title': 'Poor (< 5 hrs)'},
  ];

  // Question 9: Tooth Visual Check (Optional)
  bool _isScanning = false;
  bool _scanComplete = false;
  bool _isSubmitting = false;
  final IconData? _selectedMockImage = Icons.sentiment_satisfied_alt;
  late AnimationController _laserController;

  @override
  void initState() {
    super.initState();
    _laserController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
  }

  @override
  void dispose() {
    _laserController.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _nextStep() async {
    if (_isSubmitting) return;

    if (_currentStep == 8 && !_scanComplete) {
      _startScan();
      return;
    }

    if (_currentStep < _totalSteps - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOutCubic,
      );
    } else {
      setState(() => _isSubmitting = true);

      // Compute baseline fallback score locally in case network is unavailable
      int calculatedScore = 85;
      calculatedScore -= (_cigarettesPerDay * 2).toInt();
      calculatedScore -= (_drinksPerWeek * 1.5).toInt();
      calculatedScore -= (_selectedSymptoms.length * 3);
      if (_selectedStainLevel.contains('Moderate') || _selectedStainLevel.contains('Deep')) {
        calculatedScore -= 5;
      }
      if (_waterLiters >= 2.0) calculatedScore += 5;
      if (_brushingFrequency == 'Twice Daily' && _usesFloss) calculatedScore += 5;

      final fallbackScore = calculatedScore.clamp(40, 98);
      final healthProvider = context.read<HealthProvider>();
      healthProvider.updateScore(fallbackScore);

      final assessmentPayload = {
        'smokingDuration': '2-5 years',
        'cigarettesPerDay': _cigarettesPerDay.toInt(),
        'smokingTriggers': _selectedTriggers.toList(),
        'alcoholDrinksPerWeek': _drinksPerWeek.toInt(),
        'alcoholFrequency': _selectedFrequency,
        'waterIntakeLiters': _waterLiters,
        'sleepHours': _sleepQuality,
        'brushingFrequency': _brushingFrequency,
        'flossing': _usesFloss,
        'mouthwashUsage': _usesMouthwash,
        'oralSymptoms': _selectedSymptoms.toList(),
        'toothStainingLevel': _selectedStainLevel,
      };

      // Persist to MongoDB & compute real FastAPI ML score + risk prediction
      final res = await ApiService.submitAssessment(assessmentPayload);
      if (res['success'] == true) {
        healthProvider.applyAssessmentResult(res);
      } else {
        await healthProvider.fetchAIAnalysis();
      }
      await healthProvider.fetchAIRecommendations();

      if (!mounted) return;
      setState(() => _isSubmitting = false);

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const ScoreScreen()),
      );
    }
  }

  void _startScan() async {
    setState(() {
      _isScanning = true;
    });
    _laserController.repeat(reverse: true);

    await Future.delayed(const Duration(seconds: 2));

    if (mounted) {
      _laserController.stop();
      setState(() {
        _isScanning = false;
        _scanComplete = true;
      });
      _nextStep();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Text('Assessment (${_currentStep + 1}/$_totalSteps)'),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: LinearProgressIndicator(
            value: (_currentStep + 1) / _totalSteps,
            backgroundColor: theme.colorScheme.surface,
            color: theme.colorScheme.primary,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: PageView(
                controller: _pageController,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (idx) => setState(() => _currentStep = idx),
                children: [
                  _buildSmokingHabitStep(theme),
                  _buildSmokingTriggersStep(theme),
                  _buildAlcoholStep(theme),
                  _buildSymptomsStep(theme),
                  _buildToothStainStep(theme),
                  _buildOralHygieneStep(theme),
                  _buildWaterIntakeStep(theme),
                  _buildSleepQualityStep(theme),
                  _buildArScanStep(theme),
                  _buildSummaryStep(theme),
                ],
              ),
            ),

            // Bottom Sticky Next Action Button
            Padding(
              padding: const EdgeInsets.all(24.0),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  ),
                  onPressed: _isSubmitting ? null : _nextStep,
                  child: _isSubmitting
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                        )
                      : Text(
                          _currentStep == 8
                              ? (_scanComplete ? 'Continue to Summary' : 'Confirm Check & Continue')
                              : (_currentStep == _totalSteps - 1 ? 'Analyze with AI Model' : 'Continue'),
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSmokingHabitStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Smoking Habit', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('How many cigarettes do you smoke per day?', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 48),
          Center(
            child: Column(
              children: [
                Text('${_cigarettesPerDay.toInt()}', style: theme.textTheme.displayLarge?.copyWith(fontSize: 64, color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                const Text('cigarettes / day', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    (_cigarettesPerDay / 3).clamp(1, 10).toInt(),
                    (i) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(Icons.smoking_rooms, color: Colors.orange.shade700, size: 28),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 48),
          Slider(
            value: _cigarettesPerDay,
            min: 0,
            max: 30,
            divisions: 30,
            activeColor: theme.colorScheme.primary,
            label: '${_cigarettesPerDay.toInt()}',
            onChanged: (val) => setState(() => _cigarettesPerDay = val),
          ),
        ],
      ),
    );
  }

  Widget _buildSmokingTriggersStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Smoking Triggers', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('When do you feel the strongest urge to smoke?', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 32),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: _triggersList.map((trigger) {
              final selected = _selectedTriggers.contains(trigger);
              return ChoiceChip(
                label: Text(trigger),
                selected: selected,
                selectedColor: theme.colorScheme.primary,
                labelStyle: TextStyle(color: selected ? Colors.white : theme.colorScheme.onSurface, fontWeight: FontWeight.bold),
                onSelected: (val) {
                  setState(() {
                    if (val) {
                      _selectedTriggers.add(trigger);
                    } else {
                      _selectedTriggers.remove(trigger);
                    }
                  });
                },
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildAlcoholStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Alcohol Consumption', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('How many alcoholic drinks do you have weekly?', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 48),
          Center(
            child: Column(
              children: [
                Text('${_drinksPerWeek.toInt()}', style: theme.textTheme.displayLarge?.copyWith(fontSize: 64, color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                const Text('drinks / week', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 16)),
              ],
            ),
          ),
          const SizedBox(height: 32),
          Slider(
            value: _drinksPerWeek,
            min: 0,
            max: 20,
            divisions: 20,
            activeColor: theme.colorScheme.primary,
            onChanged: (val) => setState(() => _drinksPerWeek = val),
          ),
          const SizedBox(height: 24),
          Text('Drinking Pattern', style: theme.textTheme.titleMedium),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: _frequencyOptions.map((opt) {
              return ChoiceChip(
                label: Text(opt),
                selected: _selectedFrequency == opt,
                onSelected: (val) => setState(() => _selectedFrequency = opt),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildSymptomsStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Oral Symptoms', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('Select any oral discomfort you experience:', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 32),
          ..._symptomsList.map((symptom) {
            final isChecked = _selectedSymptoms.contains(symptom);
            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              color: isChecked ? theme.colorScheme.primary.withValues(alpha: 0.1) : theme.colorScheme.surface,
              child: CheckboxListTile(
                title: Text(symptom, style: const TextStyle(fontWeight: FontWeight.bold)),
                value: isChecked,
                activeColor: theme.colorScheme.primary,
                onChanged: (val) {
                  setState(() {
                    if (val == true) {
                      _selectedSymptoms.add(symptom);
                    } else {
                      _selectedSymptoms.remove(symptom);
                    }
                  });
                },
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildToothStainStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Tooth Color & Stains', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('Which shade best matches your teeth color?', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          ..._stainCards.map((card) {
            final isSelected = _selectedStainLevel == card['title'];
            return GestureDetector(
              onTap: () => setState(() => _selectedStainLevel = card['title']),
              child: Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(color: isSelected ? theme.colorScheme.primary : Colors.transparent, width: 2),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(color: card['color'] as Color, shape: BoxShape.circle, border: Border.all(color: Colors.grey.shade400)),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(card['title'], style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                            Text(card['desc'], style: const TextStyle(color: Colors.grey, fontSize: 13)),
                          ],
                        ),
                      ),
                      if (isSelected) Icon(Icons.check_circle, color: theme.colorScheme.primary),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildOralHygieneStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Oral Hygiene Routine', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('How do you care for your teeth daily?', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 32),
          Text('Brushing Frequency', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: ['Once Daily', 'Twice Daily', '3+ Times Daily'].map((freq) {
              return ChoiceChip(
                label: Text(freq),
                selected: _brushingFrequency == freq,
                onSelected: (val) => setState(() => _brushingFrequency = freq),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          SwitchListTile(
            title: const Text('Daily Dental Flossing', style: TextStyle(fontWeight: FontWeight.bold)),
            value: _usesFloss,
            onChanged: (val) => setState(() => _usesFloss = val),
          ),
          SwitchListTile(
            title: const Text('Antiseptic Mouthwash', style: TextStyle(fontWeight: FontWeight.bold)),
            value: _usesMouthwash,
            onChanged: (val) => setState(() => _usesMouthwash = val),
          ),
        ],
      ),
    );
  }

  Widget _buildWaterIntakeStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Water Hydration', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('Daily water intake helps prevent dry mouth & plaque build-up.', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 48),
          Center(
            child: Column(
              children: [
                Icon(Icons.water_drop, size: 72, color: Colors.blue.shade400),
                const SizedBox(height: 16),
                Text('${_waterLiters.toStringAsFixed(1)} Liters', style: theme.textTheme.displayMedium?.copyWith(color: Colors.blue.shade700, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 48),
          Slider(
            value: _waterLiters,
            min: 0.5,
            max: 5.0,
            divisions: 9,
            activeColor: Colors.blue.shade400,
            onChanged: (val) => setState(() => _waterLiters = val),
          ),
        ],
      ),
    );
  }

  Widget _buildSleepQualityStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Sleep Quality', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('Good sleep improves immune response for gum healing.', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 32),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: _sleepOptions.map((opt) {
              final isSelected = _sleepQuality == opt['title'];
              return GestureDetector(
                onTap: () => setState(() => _sleepQuality = opt['title']!),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: isSelected ? theme.colorScheme.primary.withValues(alpha: 0.15) : theme.colorScheme.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: isSelected ? theme.colorScheme.primary : Colors.grey.shade300, width: 2),
                  ),
                  child: Column(
                    children: [
                      Text(opt['emoji']!, style: const TextStyle(fontSize: 40)),
                      const SizedBox(height: 8),
                      Text(opt['title']!, style: TextStyle(fontWeight: FontWeight.bold, color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildArScanStep(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text('Visual Self-Check Step', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          const Text('Optional readiness animation before running FastAPI ML assessment analysis on your questionnaire responses.', textAlign: TextAlign.center),
          const SizedBox(height: 32),
          Stack(
            alignment: Alignment.center,
            children: [
              Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  border: Border.all(color: theme.colorScheme.primary, width: 3),
                ),
                child: Icon(_selectedMockImage ?? Icons.camera_alt, size: 80, color: theme.colorScheme.primary),
              ),
              if (_isScanning)
                AnimatedBuilder(
                  animation: _laserController,
                  builder: (context, child) {
                    return Positioned(
                      top: 40 + (140 * _laserController.value),
                      child: Container(
                        width: 200,
                        height: 3,
                        decoration: const BoxDecoration(
                          color: Colors.redAccent,
                          boxShadow: [BoxShadow(color: Colors.red, blurRadius: 10, spreadRadius: 2)],
                        ),
                      ),
                    );
                  },
                ),
            ],
          ),
          const SizedBox(height: 24),
          if (_scanComplete)
            const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Text('Smile scan completed successfully!', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
              ],
            ),
        ],
      ),
    );
  }

  Widget _buildSummaryStep(ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Assessment Summary', style: theme.textTheme.displayMedium),
          const SizedBox(height: 8),
          Text('Review your information before AI analysis:', style: theme.textTheme.bodyMedium),
          const SizedBox(height: 24),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                children: [
                  _summaryTile('Smoking', '${_cigarettesPerDay.toInt()} cigs / day'),
                  const Divider(),
                  _summaryTile('Alcohol', '${_drinksPerWeek.toInt()} drinks / week ($_selectedFrequency)'),
                  const Divider(),
                  _summaryTile('Oral Symptoms', _selectedSymptoms.join(', ')),
                  const Divider(),
                  _summaryTile('Tooth Stains', _selectedStainLevel),
                  const Divider(),
                  _summaryTile('Water Hydration', '${_waterLiters.toStringAsFixed(1)} Liters / day'),
                  const Divider(),
                  _summaryTile('Sleep Quality', _sleepQuality),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(fontWeight: FontWeight.bold)),
          Flexible(child: Text(value.isEmpty ? 'None' : value, textAlign: TextAlign.right, style: const TextStyle(color: Color(0xFF14B8A6), fontWeight: FontWeight.w600))),
        ],
      ),
    );
  }
}
