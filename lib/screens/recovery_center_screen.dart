import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/health_provider.dart';
import 'craving_timer_screen.dart';
import 'mood_tracking_screen.dart';
import 'timeline_screen.dart';
import 'expert_qa_screen.dart';
import 'money_saved_screen.dart';
import 'weekly_limits_screen.dart';
import 'alcohol_recipes_screen.dart';
import 'trigger_tracker_screen.dart';
import 'relapse_prevention_screen.dart';
import 'counselling_techniques_screen.dart';
import 'alcohol_recovery_screen.dart';
import 'guided_meditation_screen.dart';
import 'community_stories_screen.dart';

class RecoveryCenterScreen extends StatefulWidget {
  const RecoveryCenterScreen({super.key});

  @override
  State<RecoveryCenterScreen> createState() => _RecoveryCenterScreenState();
}

class _RecoveryCenterScreenState extends State<RecoveryCenterScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<HealthProvider>().fetchRecoveryData();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Recovery Center'),
          bottom: TabBar(
            indicatorColor: theme.colorScheme.primary,
            labelColor: theme.colorScheme.primary,
            unselectedLabelColor: theme.colorScheme.onSurface.withValues(alpha: 0.5),
            tabs: const [
              Tab(icon: Icon(Icons.smoke_free), text: 'Smoking'),
              Tab(icon: Icon(Icons.wine_bar), text: 'Alcohol'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _SmokingRecoveryTab(),
            _AlcoholRecoveryTab(),
          ],
        ),
      ),
    );
  }
}

class _SmokingRecoveryTab extends StatelessWidget {
  const _SmokingRecoveryTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthProvider = context.watch<HealthProvider>();
    return ListView(
      padding: const EdgeInsets.all(24.0),
      children: [
        _buildDailyChallenge(
          theme,
          'Delay your first cigarette',
          'Wait 1 hour after waking up before smoking to reduce morning craving strength.',
        ),
        const SizedBox(height: 32),
        InkWell(
          onTap: () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CounsellingTechniquesScreen()));
          },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.psychology, size: 40, color: theme.colorScheme.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recovery Plan AI', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text('Find the best smoking counselling technique for you.', style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        Text('Quick Actions', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                context, theme, Icons.timer, 'Craving Timer', theme.colorScheme.primary,
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CravingTimerScreen()));
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildActionCard(
                context, theme, Icons.mood, 'Mood Log', theme.colorScheme.secondary,
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MoodTrackingScreen()));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),
        ListTile(
          leading: const Icon(Icons.radar, color: Colors.purple),
          title: Text('Smoking Trigger Tracker', style: theme.textTheme.titleLarge),
          subtitle: const Text('Log what causes your tobacco cravings.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TriggerTrackerScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.shield, color: Colors.blue),
          title: Text('Relapse Prevention', style: theme.textTheme.titleLarge),
          subtitle: const Text('Strategies to stay clean.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RelapsePreventionScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.self_improvement_rounded, color: Colors.teal),
          title: Text('Guided Meditation', style: theme.textTheme.titleLarge),
          subtitle: const Text('Mindfulness breathing to calm tobacco & alcohol urges.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const GuidedMeditationScreen())),
        ),
        ListTile(
          leading: Icon(Icons.timeline, color: theme.colorScheme.primary),
          title: Text('Quit Timeline', style: theme.textTheme.titleLarge),
          subtitle: const Text('Track health benefits over time.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TimelineScreen())),
        ),
        ListTile(
          leading: Icon(Icons.question_answer, color: theme.colorScheme.secondary),
          title: Text('Expert Q&A', style: theme.textTheme.titleLarge),
          subtitle: const Text('Read answers from dental specialists.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpertQaScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.savings, color: Colors.green),
          title: Text('Money Saved', style: theme.textTheme.titleLarge),
          subtitle: const Text('See how much you\'ve saved.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MoneySavedScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.groups_rounded, color: Colors.teal),
          title: Text('Community Stories', style: theme.textTheme.titleLarge),
          subtitle: const Text('Read & share recovery journeys.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CommunityStoriesScreen())),
        ),
        const SizedBox(height: 32),
        Text('Your Progress', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              Text('Smoke-Free Streak', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 8),
              Text('${healthProvider.smokeFreeDays} Days', style: theme.textTheme.displayMedium?.copyWith(color: theme.colorScheme.primary)),
              if (healthProvider.smokingRecovery?['recoveryStage'] != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${healthProvider.smokingRecovery!['recoveryStage']} • ${healthProvider.smokingRecovery!['cigarettesAvoided'] ?? 0} avoided',
                  style: theme.textTheme.bodySmall,
                ),
              ],
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: (healthProvider.smokeFreeDays / 7).clamp(0.0, 1.0),
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Text('Next milestone: ${healthProvider.smokeFreeDays < 7 ? "1 Week" : "30 Days"}', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDailyChallenge(ThemeData theme, String title, String desc) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [theme.colorScheme.secondary, theme.colorScheme.primary],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.star, color: Colors.white),
              const SizedBox(width: 8),
              Text('Daily Challenge', style: theme.textTheme.titleLarge?.copyWith(color: Colors.white)),
            ],
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          Text(desc, style: TextStyle(color: Colors.white.withValues(alpha: 0.9))),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, ThemeData theme, IconData icon, String label, Color color, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 12),
            Text(label, style: theme.textTheme.titleLarge?.copyWith(fontSize: 16)),
          ],
        ),
      ),
    );
  }
}

class _AlcoholRecoveryTab extends StatelessWidget {
  const _AlcoholRecoveryTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthProvider = context.watch<HealthProvider>();
    final int alcoholFreeDays = healthProvider.alcoholFreeDays;
    final dynamic unitsSaved = healthProvider.alcoholRecovery?['unitsSaved'];
    return ListView(
      padding: const EdgeInsets.all(24.0),
      children: [
        _buildDailyChallenge(
          theme,
          'Replace with sparkling water',
          'Swap your usual evening drink with a cold sparkling water or mocktail to break the habit.',
        ),
        const SizedBox(height: 32),
        InkWell(
          onTap: () {
            Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlcoholRecoveryScreen()));
          },
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: theme.colorScheme.primary.withValues(alpha: 0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.psychology, size: 40, color: theme.colorScheme.primary),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Recovery Plan AI', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 4),
                      Text('Find the best alcohol counselling technique for you.', style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.grey),
              ],
            ),
          ),
        ),
        const SizedBox(height: 32),
        Text('Quick Actions', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: _buildActionCard(
                context, theme, Icons.local_drink, 'Mocktail Recipes', theme.colorScheme.primary,
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlcoholRecipesScreen()));
                },
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: _buildActionCard(
                context, theme, Icons.format_list_numbered, 'Weekly Limits', theme.colorScheme.secondary,
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(builder: (_) => const WeeklyLimitsScreen()));
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 32),
        ListTile(
          leading: const Icon(Icons.radar, color: Colors.purple),
          title: Text('Drinking Trigger Tracker', style: theme.textTheme.titleLarge),
          subtitle: const Text('Log emotional and social drinking triggers.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TriggerTrackerScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.shield, color: Colors.blue),
          title: Text('Relapse Prevention', style: theme.textTheme.titleLarge),
          subtitle: const Text('High-risk social situations & coping tactics.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const RelapsePreventionScreen())),
        ),
        ListTile(
          leading: Icon(Icons.local_bar, color: theme.colorScheme.primary),
          title: Text('Healthy Substitutions', style: theme.textTheme.titleLarge),
          subtitle: const Text('Delicious non-alcoholic mocktail alternatives.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AlcoholRecipesScreen())),
        ),
        ListTile(
          leading: Icon(Icons.timeline, color: theme.colorScheme.primary),
          title: Text('Reduction Timeline', style: theme.textTheme.titleLarge),
          subtitle: const Text('Track liver & oral health recovery milestones.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TimelineScreen())),
        ),
        ListTile(
          leading: Icon(Icons.question_answer, color: theme.colorScheme.secondary),
          title: Text('Expert Q&A', style: theme.textTheme.titleLarge),
          subtitle: const Text('Dental & addiction specialist answers.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ExpertQaScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.savings, color: Colors.green),
          title: Text('Money Saved', style: theme.textTheme.titleLarge),
          subtitle: const Text('Calculate financial savings from reducing alcohol.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const MoneySavedScreen())),
        ),
        ListTile(
          leading: const Icon(Icons.groups_rounded, color: Colors.teal),
          title: Text('Community Stories', style: theme.textTheme.titleLarge),
          subtitle: const Text('Read & share peer recovery journeys.'),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CommunityStoriesScreen())),
        ),
        const SizedBox(height: 32),
        Text('Your Progress', style: theme.textTheme.headlineMedium),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: theme.colorScheme.outline.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              Text('Alcohol-Free Streak', style: theme.textTheme.bodyMedium),
              const SizedBox(height: 8),
              Text('$alcoholFreeDays Days', style: theme.textTheme.displayMedium?.copyWith(color: theme.colorScheme.primary)),
              if (unitsSaved != null) ...[
                const SizedBox(height: 4),
                Text('$unitsSaved drink units avoided', style: theme.textTheme.bodySmall),
              ],
              const SizedBox(height: 16),
              LinearProgressIndicator(
                value: (alcoholFreeDays / 14).clamp(0.0, 1.0),
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 8),
              Text('Next milestone: ${alcoholFreeDays < 7 ? "7 Days" : "14 Days"}', style: theme.textTheme.bodySmall),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDailyChallenge(ThemeData theme, String title, String desc) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [theme.colorScheme.secondary, theme.colorScheme.primary],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.star, color: Colors.white),
              const SizedBox(width: 8),
              Text('Daily Challenge', style: theme.textTheme.titleLarge?.copyWith(color: Colors.white)),
            ],
          ),
          const SizedBox(height: 12),
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
          const SizedBox(height: 4),
          Text(desc, style: TextStyle(color: Colors.white.withValues(alpha: 0.9))),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, ThemeData theme, IconData icon, String label, Color color, {VoidCallback? onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 40, color: color),
            const SizedBox(height: 12),
            Text(label, style: theme.textTheme.titleLarge?.copyWith(fontSize: 16)),
          ],
        ),
      ),
    );
  }
}
