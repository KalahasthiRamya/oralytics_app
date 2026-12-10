import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../providers/health_provider.dart';
import 'main_navigation.dart';
import 'login_screen.dart';

class ScoreScreen extends StatefulWidget {
  final bool fromImageScanDemo;
  const ScoreScreen({super.key, this.fromImageScanDemo = false});

  @override
  State<ScoreScreen> createState() => _ScoreScreenState();
}

class _ScoreScreenState extends State<ScoreScreen> {
  bool _startAnimations = false;

  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _startAnimations = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userProvider = context.watch<UserProvider>();
    final healthProvider = context.watch<HealthProvider>();
    final int targetScore = healthProvider.oralHealthScore;
    final isLoggedIn = userProvider.isLoggedIn;
    final rb = healthProvider.riskBreakdown;
    final bool hasLiveBreakdown = rb != null && rb.isNotEmpty;

    final double gumRisk = hasLiveBreakdown
        ? (((rb['gumBleedingRisk'] ?? rb['gumDiseaseRisk'] ?? 45) as num).toDouble() / 100.0).clamp(0.0, 1.0)
        : 0.45;
    final double stainRisk = hasLiveBreakdown
        ? (((rb['enamelStainRisk'] ?? rb['toothStainingRisk'] ?? 65) as num).toDouble() / 100.0).clamp(0.0, 1.0)
        : 0.65;
    final double dryRisk = hasLiveBreakdown
        ? (((rb['dryMouthRisk'] ?? 30) as num).toDouble() / 100.0).clamp(0.0, 1.0)
        : 0.30;
    final double? badBreathRisk = hasLiveBreakdown && rb['badBreathRisk'] is num
        ? ((rb['badBreathRisk'] as num).toDouble() / 100.0).clamp(0.0, 1.0)
        : null;
    final String? overallRiskLevel = rb?['overallRiskLevel']?.toString();
    final String? aiSummary = healthProvider.aiSummaryText;
    final List<Map<String, dynamic>> aiGoals = healthProvider.aiDailyGoals;

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 40),
              AnimatedOpacity(
                opacity: _startAnimations ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 800),
                child: Text(
                  'Assessment Summary',
                  style: theme.textTheme.displayMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 36),
              
              // Animated Circular Score
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: _startAnimations ? 1.0 : 0.0),
                  duration: const Duration(milliseconds: 2000),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) {
                    final currentScore = (targetScore * value).toInt();
                    return SizedBox(
                      width: 220,
                      height: 220,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: value * (targetScore / 100),
                            strokeWidth: 16,
                            backgroundColor: theme.colorScheme.surface,
                            color: theme.colorScheme.primary,
                          ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '$currentScore',
                                    style: theme.textTheme.displayLarge?.copyWith(
                                      fontWeight: FontWeight.bold,
                                      color: theme.colorScheme.primary,
                                    ),
                                  ),
                                  Text(
                                    'Baseline Questionnaire Score',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              // Score Source Explanation Card
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Text(
                  hasLiveBreakdown && aiSummary != null && aiSummary.isNotEmpty
                      ? 'Score Source: Calculated from your lifestyle and self-reported health assessment (${healthProvider.isMachineLearning ? "FastAPI ML Model" : "Clinical Engine"}). $aiSummary'
                      : 'Score Source: Calculated from your lifestyle and self-reported health assessment questionnaire responses. It is not an image-analysis result.',
                  style: theme.textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 36),
              
              Text(
                hasLiveBreakdown
                    ? (healthProvider.isMachineLearning ? 'AI/ML Risk Breakdown${overallRiskLevel != null ? " ($overallRiskLevel)" : ""}' : 'Clinical Risk Breakdown')
                    : 'Illustrative Risk Breakdown',
                style: theme.textTheme.headlineMedium,
              ),
              const SizedBox(height: 4),
              Text(
                hasLiveBreakdown
                    ? 'Predicted risk percentages calculated from your latest health assessment (educational awareness only; not a clinical diagnosis).'
                    : 'Illustrative risk levels based on questionnaire lifestyle inputs; not derived from image diagnostics.',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              const SizedBox(height: 16),
              
              _buildAnimatedRiskBar(theme, hasLiveBreakdown ? 'Gum Bleeding Risk' : 'Gum Bleeding Risk (Illustrative)', gumRisk, Colors.orange, 0),
              const SizedBox(height: 16),
              _buildAnimatedRiskBar(theme, hasLiveBreakdown ? 'Enamel Stain Risk' : 'Enamel Stain Risk (Illustrative)', stainRisk, Colors.redAccent, 1),
              const SizedBox(height: 16),
              _buildAnimatedRiskBar(theme, hasLiveBreakdown ? 'Dry Mouth Risk' : 'Dry Mouth Risk (Illustrative)', dryRisk, Colors.amber, 2),
              if (badBreathRisk != null) ...[
                const SizedBox(height: 16),
                _buildAnimatedRiskBar(theme, 'Halitosis / Bad Breath Risk', badBreathRisk, Colors.teal, 3),
              ],
              
              const SizedBox(height: 32),
              Text('AI Personalized Plan', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 16),
              
              if (aiGoals.isNotEmpty)
                ...aiGoals.asMap().entries.map((entry) => Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _buildAnimatedRecommendation(
                    theme,
                    entry.value['completed'] == true ? Icons.check_circle_outline : Icons.track_changes,
                    'Goal #${entry.key + 1}',
                    entry.value['text']?.toString() ?? '',
                    entry.key,
                  ),
                ))
              else ...[
                _buildAnimatedRecommendation(
                  theme,
                  Icons.water_drop,
                  'Hydration Goal',
                  'Drink 2.5L water daily to relieve dry mouth symptoms.',
                  0,
                ),
                const SizedBox(height: 12),
                _buildAnimatedRecommendation(
                  theme,
                  Icons.smoke_free,
                  'Smoking Delay',
                  'Delay first morning cigarette by 1 hour to reduce plaque build-up.',
                  1,
                ),
              ],
              
              const SizedBox(height: 36),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.medical_information_outlined, size: 18, color: theme.colorScheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Medical Notice: This wellness summary is for educational guidance only and does not replace regular professional examinations by a licensed dentist.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              AnimatedOpacity(
                opacity: _startAnimations ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 1000),
                child: ElevatedButton(
                  onPressed: () {
                    if (isLoggedIn) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (_) => const MainNavigation()),
                            (route) => false,
                          );
                        }
                      });
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Analysis Complete! Please Sign In to access your Home Dashboard.'),
                          backgroundColor: Colors.green,
                          duration: Duration(seconds: 3),
                        ),
                      );
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(
                              builder: (_) => LoginScreen(
                                prefilledEmail: userProvider.email,
                              ),
                            ),
                            (route) => false,
                          );
                        }
                      });
                    }
                  },
                  child: Text(isLoggedIn ? 'Go to Dashboard' : 'Proceed to Sign In'),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAnimatedRiskBar(ThemeData theme, String label, double percentage, Color color, int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: _startAnimations ? percentage : 0.0),
      duration: Duration(milliseconds: 1000 + (index * 300)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
                const SizedBox(width: 8),
                Text('${(value * 100).toInt()}%', style: theme.textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 8),
            LinearProgressIndicator(
              value: value,
              backgroundColor: theme.colorScheme.surface,
              color: color,
              minHeight: 12,
              borderRadius: BorderRadius.circular(6),
            ),
          ],
        );
      },
    );
  }

  Widget _buildAnimatedRecommendation(ThemeData theme, IconData icon, String title, String desc, int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: _startAnimations ? 1.0 : 0.0),
      duration: Duration(milliseconds: 800 + (index * 200)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(50 * (1 - value), 0),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: theme.colorScheme.primary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleLarge),
                    const SizedBox(height: 4),
                    Text(desc, style: theme.textTheme.bodyMedium),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
