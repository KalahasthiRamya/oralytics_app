import 'package:flutter/material.dart';

class ExpertQaScreen extends StatelessWidget {
  const ExpertQaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Expert Q&A'),
        elevation: 0,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(Icons.health_and_safety, size: 48, color: theme.colorScheme.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    'Answers to common questions from dental and addiction specialists.',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),
          _buildQaItem(
            theme,
            'How long does it take for my gums to heal after quitting?',
            'Dr. Smith (Periodontist): "Typically, you will see a reduction in inflammation and bleeding within 2 to 4 weeks. Full healing depends on the severity of the damage, but the vascular system begins to repair itself almost immediately."',
          ),
          _buildQaItem(
            theme,
            'Are nicotine patches safe for my teeth?',
            'Dr. Lee (Dentist): "Yes, patches are completely safe for your oral health. They bypass the mouth entirely, unlike nicotine gum or lozenges, which can sometimes cause irritation or sugar-related decay if not sugar-free."',
          ),
          _buildQaItem(
            theme,
            'Why does my mouth feel dry when I crave a cigarette?',
            'Sarah (Addiction Counselor): "Cravings trigger a stress response in the body (fight or flight), which naturally decreases saliva production. Sipping water during a craving not only distracts you but physically relieves the dry mouth."',
          ),
        ],
      ),
    );
  }

  Widget _buildQaItem(ThemeData theme, String question, String answer) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Q: $question',
            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: theme.colorScheme.background),
            ),
            child: Text(
              'A: $answer',
              style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic),
            ),
          ),
        ],
      ),
    );
  }
}
