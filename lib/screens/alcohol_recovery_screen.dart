import 'package:flutter/material.dart';

class AlcoholRecoveryScreen extends StatefulWidget {
  const AlcoholRecoveryScreen({super.key});

  @override
  State<AlcoholRecoveryScreen> createState() => _AlcoholRecoveryScreenState();
}

class _AlcoholRecoveryScreenState extends State<AlcoholRecoveryScreen> with TickerProviderStateMixin {
  int? _expandedIndex;
  int? _selectedIndex;
  bool _startAnimations = false;

  final List<Map<String, String>> _techniques = [
    {
      'title': 'Wait-Out Technique (Urge Surfing)',
      'purpose': 'Help tolerate alcohol cravings without acting on them.',
      'explanation': 'Alcohol urges peak within 10-15 minutes and fade. Observe the urge like a wave without giving in.',
      'example': 'Set a 15-minute timer when a drink craving hits. Drink cold water until it passes.',
    },
    {
      'title': 'Drinking Trigger Identification',
      'purpose': 'Recognize emotional and social cues that trigger drinking.',
      'explanation': 'Identify stress, social gatherings, or specific times of day and prepare healthy responses.',
      'example': 'Stress after work → 10 min walk instead of happy hour drink.',
    },
    {
      'title': 'Healthy Alternatives & Mocktails',
      'purpose': 'Replace alcoholic beverages with satisfying non-alcoholic options.',
      'explanation': 'Substitute alcohol with sparkling limeade, iced herbal tea, or kombucha.',
      'example': 'Hold a glass of sparkling mint water at parties to feel comfortable.',
    },
    {
      'title': 'Gradual Reduction (Tapering)',
      'purpose': 'Progressively lower alcohol intake to avoid withdrawal.',
      'explanation': 'Cut down unit consumption systematically week by week.',
      'example': 'Reducing 4 drinks/night to 2/night, then to zero on weekdays.',
    },
    {
      'title': 'Refusal Skills Training',
      'purpose': 'Build confidence in politely refusing drinks in social settings.',
      'explanation': 'Practice firm, polite refusal responses before social events.',
      'example': 'Saying "No thanks, I\'m sticking to sparkling water tonight!"',
    },
    {
      'title': 'Self-Monitoring & Drinking Diary',
      'purpose': 'Maintain awareness of drinking habits and triggers.',
      'explanation': 'Track time, place, mood, and volume whenever alcohol is consumed.',
      'example': 'Logging daily drink counts in the Oralytics app.',
    },
    {
      'title': 'Relapse Prevention Planning',
      'purpose': 'Prepare for high-risk situations and prevent slips.',
      'explanation': 'Establish "If-Then" action plans for parties, stress, and celebrations.',
      'example': 'If feeling stressed at 8 PM, then make a chamomile tea.',
    },
    {
      'title': 'Motivational Reflection',
      'purpose': 'Strengthen internal commitment to oral health & wellness.',
      'explanation': 'Reflect on personal health benefits like reduced gum inflammation and fresher breath.',
      'example': 'Reading daily personal reasons for quitting alcohol.',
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
        title: const Text('Alcohol Recovery Techniques'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          // AI Recommendation Banner (Matches Counselling Techniques Screen)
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
