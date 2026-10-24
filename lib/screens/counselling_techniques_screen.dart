import 'package:flutter/material.dart';

class CounsellingTechniquesScreen extends StatefulWidget {
  const CounsellingTechniquesScreen({super.key});

  @override
  State<CounsellingTechniquesScreen> createState() => _CounsellingTechniquesScreenState();
}

class _CounsellingTechniquesScreenState extends State<CounsellingTechniquesScreen> {
  int? _expandedIndex;
  int? _selectedIndex;
  bool _startAnimations = false;

  final List<Map<String, String>> _techniques = [
    {
      'title': 'Wait-Out Technique (Urge Surfing)',
      'purpose': 'Help tolerate smoking cravings without acting on them.',
      'explanation': 'Cravings peak and fade within 5 to 10 minutes. Learn to observe, accept, and wait out the craving wave.',
      'example': 'When an urge hits after a meal, drink a cold glass of iced water and wait 10 minutes.',
    },
    {
      'title': 'Cue Exposure Technique',
      'purpose': 'Helps reduce conditioned craving response to specific cues.',
      'explanation': 'Gradually expose yourself to smoking-related cues without actually using tobacco, breaking the link between cues and cravings.',
      'example': 'Sitting in your usual smoking spot after meals but chewing mint gum instead.',
    },
    {
      'title': 'Trigger Identification & Coping',
      'purpose': 'Recognize triggers that lead to tobacco use and develop coping strategies.',
      'explanation': 'Identify physical, emotional, and social triggers and plan alternative responses.',
      'example': 'Stress → 4-7-8 deep breathing, Social → say "I\'ve quit", Boredom → take a walk.',
    },
    {
      'title': 'Tapering (Gradual Reduction)',
      'purpose': 'Reduce use gradually to minimize withdrawal symptoms.',
      'explanation': 'Cut down cigarette use step-by-step.',
      'example': 'Going from 10 → 8 → 6 → 4 → 0 cigarettes per day.',
    },
    {
      'title': 'Substitution / Replacement',
      'purpose': 'Replace tobacco habit with safer alternatives.',
      'explanation': 'Use sugar-free mints, fennel seeds, carrot sticks, or toothpicks.',
      'example': 'Chewing xylitol gum when feeling the urge to smoke.',
    },
    {
      'title': 'Self-Monitoring & Smoking Diary',
      'purpose': 'Make you aware of your use patterns.',
      'explanation': 'Record time, place, emotion, and reason for tobacco use.',
      'example': 'Logging every cigarette and trigger in the Oralytics app.',
    },
    {
      'title': 'Relapse Prevention',
      'purpose': 'Prevent relapse and handle high-risk situations.',
      'explanation': 'Identify triggers, plan "If-Then" responses, and view relapse as learning.',
      'example': 'If offered a cigarette at a party, then say "No thanks, I quit!"',
    },
    {
      'title': 'Motivational Reflection',
      'purpose': 'Strengthen internal motivation.',
      'explanation': 'Reflect on personal health benefits like cleaner breath, healthier gums, and whiter teeth.',
      'example': 'Writing down your deep personal reasons for quitting smoking.',
    },
  ];

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) setState(() => _startAnimations = true);
    });
  }

  void _handleSelect(int index) {
    setState(() {
      _selectedIndex = index;
    });
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${_techniques[index]['title']} selected for your plan!'),
        backgroundColor: Theme.of(context).colorScheme.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Smoking Recovery Techniques'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          // AI Recommendation Banner (Matches Screenshot)
          AnimatedOpacity(
            opacity: _startAnimations ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 800),
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary,
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: theme.colorScheme.primary.withValues(alpha: 0.3),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  )
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.psychology, color: Colors.white, size: 24),
                      SizedBox(width: 8),
                      Text('AI Recommendation', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Based on your logged triggers (Stress, Short bursts of cravings), the AI suggests:',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Wait-Out Technique (Urge Surfing)',
                    style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: theme.colorScheme.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                    ),
                    onPressed: () => _handleSelect(0),
                    child: Text(
                      _selectedIndex == 0 ? 'AI Suggestion Selected ✓' : 'Select AI Suggestion',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 32),
          
          Text('Recovery Techniques', style: theme.textTheme.headlineMedium),
          const SizedBox(height: 16),
          
          ...List.generate(_techniques.length, (index) => _buildTechniqueCard(theme, index)),
        ],
      ),
    );
  }

  Widget _buildTechniqueCard(ThemeData theme, int index) {
    final technique = _techniques[index];
    final isExpanded = _expandedIndex == index;
    final isSelected = _selectedIndex == index;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 300),
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isSelected 
              ? theme.colorScheme.primary 
              : theme.colorScheme.outline.withValues(alpha: 0.1),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          if (isSelected)
            BoxShadow(color: theme.colorScheme.primary.withValues(alpha: 0.2), blurRadius: 10, spreadRadius: 1),
        ],
      ),
      child: Column(
        children: [
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            title: Text(
              technique['title']!,
              style: theme.textTheme.titleLarge?.copyWith(
                color: isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurface,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4.0),
              child: Text(technique['purpose']!, style: theme.textTheme.bodyMedium),
            ),
            trailing: IconButton(
              icon: Icon(isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down),
              onPressed: () {
                setState(() {
                  _expandedIndex = isExpanded ? null : index;
                });
              },
            ),
            onTap: () {
              setState(() {
                _expandedIndex = isExpanded ? null : index;
              });
            },
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Divider(),
                  const SizedBox(height: 12),
                  Text('Explanation:', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(technique['explanation']!, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 12),
                  Text('Example:', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(technique['example']!, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: isSelected ? Colors.green : theme.colorScheme.primary,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: () => _handleSelect(index),
                      child: Text(isSelected ? 'Selected Strategy ✓' : 'Select Strategy'),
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
