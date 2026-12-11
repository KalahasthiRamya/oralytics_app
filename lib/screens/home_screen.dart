import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../providers/health_provider.dart';
import '../widgets/responsive_layout.dart';
import '../widgets/responsive_card.dart';
import '../widgets/responsive_grid.dart';
import '../widgets/interactive_tooth_map.dart';
import 'chat_assistant_screen.dart';
import 'oral_cancer_awareness_screen.dart';
import 'notifications_screen.dart';
import 'profile_screen.dart';
import 'dental_profile_screen.dart';
import 'assessment_screen.dart';
import 'score_screen.dart';
import 'community_stories_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<HealthProvider>().fetchDailySummary();
      }
    });
  }

  void _showCigaretteLoggingModal(BuildContext context) {
    int count = 1;
    String trigger = 'Stress';
    bool isSaving = false;
    final triggers = ['Stress', 'Social', 'After meals', 'Anxiety', 'Boredom'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(left: 28, right: 28, top: 28, bottom: MediaQuery.of(ctx).viewInsets.bottom + 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              Row(
                children: [
                  Icon(Icons.smoking_rooms, color: Colors.orange.shade700, size: 32),
                  const SizedBox(width: 12),
                  Text('Log Cigarette', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.outlined(
                    icon: const Icon(Icons.remove),
                    onPressed: isSaving ? null : () => setModalState(() { if (count > 1) count--; }),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Text('$count', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
                  ),
                  IconButton.outlined(
                    icon: const Icon(Icons.add),
                    onPressed: isSaving ? null : () => setModalState(() => count++),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Align(alignment: Alignment.centerLeft, child: Text('Select Primary Trigger:', style: TextStyle(fontWeight: FontWeight.bold))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: triggers.map((t) => ChoiceChip(
                  label: Text(t),
                  selected: trigger == t,
                  onSelected: isSaving ? null : (val) => setModalState(() => trigger = t),
                )).toList(),
              ),
              const SizedBox(height: 28),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                onPressed: isSaving ? null : () async {
                  setModalState(() => isSaving = true);
                  final res = await context.read<HealthProvider>().logSmokingHabit(count: count, trigger: trigger);
                  if (!ctx.mounted) return;
                  if (res['success'] == true) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Logged $count cigarette(s) ($trigger trigger). Keep going!'),
                        backgroundColor: Colors.orange.shade800,
                      ),
                    );
                  } else {
                    setModalState(() => isSaving = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res['message'] ?? 'Failed to log cigarette. Please try again.'),
                        backgroundColor: Colors.red.shade700,
                      ),
                    );
                  }
                },
                child: isSaving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Save Log Entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showAlcoholLoggingModal(BuildContext context) {
    int count = 1;
    String drinkType = 'Beer';
    bool isSaving = false;
    final drinks = ['Beer', 'Wine', 'Cocktail', 'Spirits'];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(left: 28, right: 28, top: 28, bottom: MediaQuery.of(ctx).viewInsets.bottom + 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
              const SizedBox(height: 20),
              Row(
                children: [
                  const Icon(Icons.wine_bar, color: Colors.purple, size: 32),
                  const SizedBox(width: 12),
                  Text('Log Drink', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton.outlined(
                    icon: const Icon(Icons.remove),
                    onPressed: isSaving ? null : () => setModalState(() { if (count > 1) count--; }),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0),
                    child: Text('$count', style: const TextStyle(fontSize: 36, fontWeight: FontWeight.bold)),
                  ),
                  IconButton.outlined(
                    icon: const Icon(Icons.add),
                    onPressed: isSaving ? null : () => setModalState(() => count++),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Align(alignment: Alignment.centerLeft, child: Text('Select Drink Type:', style: TextStyle(fontWeight: FontWeight.bold))),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: drinks.map((d) => ChoiceChip(
                  label: Text(d),
                  selected: drinkType == d,
                  onSelected: isSaving ? null : (val) => setModalState(() => drinkType = d),
                )).toList(),
              ),
              const SizedBox(height: 28),
              ElevatedButton(
                style: ElevatedButton.styleFrom(minimumSize: const Size(double.infinity, 50)),
                onPressed: isSaving ? null : () async {
                  setModalState(() => isSaving = true);
                  final res = await context.read<HealthProvider>().logAlcoholHabit(count: count, drinkType: drinkType);
                  if (!ctx.mounted) return;
                  if (res['success'] == true) {
                    Navigator.pop(ctx);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Logged $count $drinkType(s).'),
                        backgroundColor: Colors.purple.shade700,
                      ),
                    );
                  } else {
                    setModalState(() => isSaving = false);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(res['message'] ?? 'Failed to log drink. Please try again.'),
                        backgroundColor: Colors.red.shade700,
                      ),
                    );
                  }
                },
                child: isSaving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                    : const Text('Save Log Entry'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showWaterLoggingModal(BuildContext context) {
    bool isSaving = false;
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) {
          final currentWater = context.watch<HealthProvider>().todayWaterLiters;
          return Padding(
            padding: const EdgeInsets.all(28.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2))),
                const SizedBox(height: 20),
                const Icon(Icons.water_drop, color: Colors.blue, size: 48),
                const SizedBox(height: 12),
                Text('Hydration Logger', style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Current Today: ${currentWater.toStringAsFixed(1)} L / 2.5 L Goal', style: const TextStyle(color: Colors.grey)),
                const SizedBox(height: 24),
                if (isSaving)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: CircularProgressIndicator(),
                  )
                else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () async {
                          setModalState(() => isSaving = true);
                          final res = await context.read<HealthProvider>().logWaterIntake(liters: 0.25);
                          if (!ctx.mounted) return;
                          if (res['success'] == true) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Logged 0.25L water intake. Stay hydrated!'), backgroundColor: Colors.blue),
                            );
                          } else {
                            setModalState(() => isSaving = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res['message'] ?? 'Failed to log water.'), backgroundColor: Colors.red),
                            );
                          }
                        },
                        icon: const Icon(Icons.local_drink),
                        label: const Text('+ 250 ml'),
                      ),
                      ElevatedButton.icon(
                        onPressed: () async {
                          setModalState(() => isSaving = true);
                          final res = await context.read<HealthProvider>().logWaterIntake(liters: 0.5);
                          if (!ctx.mounted) return;
                          if (res['success'] == true) {
                            Navigator.pop(ctx);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Logged 0.50L water intake. Great job!'), backgroundColor: Colors.blue),
                            );
                          } else {
                            setModalState(() => isSaving = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text(res['message'] ?? 'Failed to log water.'), backgroundColor: Colors.red),
                            );
                          }
                        },
                        icon: const Icon(Icons.local_drink),
                        label: const Text('+ 500 ml'),
                      ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final userProvider = context.watch<UserProvider>();
    final healthProvider = context.watch<HealthProvider>();
    final isDesktop = ResponsiveLayout.isDesktop(context);

    return SingleChildScrollView(
      padding: EdgeInsets.all(isDesktop ? 32.0 : 20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Greeting Banner
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Good Morning,', style: theme.textTheme.bodyLarge),
                    Text(
                      userProvider.name.split(' ').first,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              if (!isDesktop)
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.notifications_outlined),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen())),
                    ),
                    IconButton(
                      icon: const Icon(Icons.person_outline),
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
                    ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 20),

          // Top Row: Oral Health Score Hero Card + Summary Stats
          Row(
            children: [
              Expanded(
                flex: isDesktop ? 2 : 1,
                child: ResponsiveCard(
                  padding: const EdgeInsets.all(24.0),
                  child: Row(
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          SizedBox(
                            width: 90,
                            height: 90,
                            child: CircularProgressIndicator(
                              value: healthProvider.oralHealthScore / 100,
                              strokeWidth: 10,
                              backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.15),
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          Text(
                            '${healthProvider.oralHealthScore}',
                            style: theme.textTheme.headlineMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 24),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 6,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('Oral Health Index', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: Colors.green.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Text('Optimal', style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12)),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Your microvascular gum health and enamel resistance indices are strong. Keep up your hydration & brushing routine!',
                              style: theme.textTheme.bodyMedium,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),

          // Metric Cards Grid
          ResponsiveGrid(
            mobileCrossAxisCount: 2,
            tabletCrossAxisCount: 2,
            desktopCrossAxisCount: 4,
            spacing: 16,
            runSpacing: 16,
            children: [
              _buildStatMetricCard(
                context,
                'Smoke-Free Days',
                '${healthProvider.smokeFreeDays} Days Streak',
                Icons.smoking_rooms,
                Colors.orange,
              ),
              _buildStatMetricCard(
                context,
                'Alcohol-Free Days',
                '${healthProvider.alcoholFreeDays} Days Streak',
                Icons.wine_bar,
                Colors.purple,
              ),
              _buildStatMetricCard(
                context,
                'Hydration Goal',
                '${healthProvider.todayWaterLiters.toStringAsFixed(1)}L / 2.5L',
                Icons.water_drop,
                Colors.blue,
              ),
              _buildStatMetricCard(
                context,
                'Money Saved',
                '\$${healthProvider.moneySaved.toStringAsFixed(2)}',
                Icons.savings_rounded,
                Colors.teal,
              ),
            ],
          ),
          const SizedBox(height: 28),

          // Quick Habit Loggers Grid
          Text('Quick Habit Logger', style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),

          ResponsiveGrid(
            mobileCrossAxisCount: 1,
            tabletCrossAxisCount: 2,
            desktopCrossAxisCount: 4,
            spacing: 16,
            runSpacing: 16,
            children: [
              _buildQuickLogCard(
                context,
                theme,
                'Cigarettes',
                '${healthProvider.todayCigarettes} logged today',
                Icons.smoking_rooms,
                Colors.orange,
                onTap: () => _showCigaretteLoggingModal(context),
              ),
              _buildQuickLogCard(
                context,
                theme,
                'Alcohol Drinks',
                '${healthProvider.todayDrinks} logged today',
                Icons.wine_bar,
                Colors.purple,
                onTap: () => _showAlcoholLoggingModal(context),
              ),
              _buildQuickLogCard(
                context,
                theme,
                'Water Hydration',
                '${healthProvider.todayWaterLiters.toStringAsFixed(1)}L / 2.5L Goal',
                Icons.water_drop,
                Colors.blue,
                onTap: () => _showWaterLoggingModal(context),
              ),
              ResponsiveCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.cleaning_services, color: theme.colorScheme.primary),
                        const SizedBox(width: 8),
                        Text('Brushing', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: FilterChip(
                            label: const Text('AM', style: TextStyle(fontSize: 12)),
                            selected: healthProvider.morningBrushed,
                            onSelected: (val) async {
                              final res = await context.read<HealthProvider>().logBrushingHabit(
                                morning: val,
                                night: healthProvider.nightBrushed,
                              );
                              if (context.mounted && res['success'] != true) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(res['message'] ?? 'Failed to update AM brushing.')),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: FilterChip(
                            label: const Text('PM', style: TextStyle(fontSize: 12)),
                            selected: healthProvider.nightBrushed,
                            onSelected: (val) async {
                              final res = await context.read<HealthProvider>().logBrushingHabit(
                                morning: healthProvider.morningBrushed,
                                night: val,
                              );
                              if (context.mounted && res['success'] != true) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(res['message'] ?? 'Failed to update PM brushing.')),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    )
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 32),

          // Interactive Tooth Map & Clinical Insights (responsive across Mobile, Tablet, and Desktop)
          LayoutBuilder(
            builder: (context, constraints) {
              final toothMapCard = ResponsiveCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Interactive Tooth Map',
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(builder: (_) => const DentalProfileScreen()),
                            );
                          },
                          icon: const Icon(Icons.zoom_in, size: 18),
                          label: const Text('32 Tooth Arch'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    InteractiveToothMap(userId: userProvider.uid),
                  ],
                ),
              );

              final actionCardsColumn = Column(
                children: [
                  // AI Insights Action Card
                  ResponsiveCard(
                    padding: const EdgeInsets.all(20),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ChatAssistantScreen())),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.primary, size: 32),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('AI Dental Assistant', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
                              const SizedBox(height: 4),
                              const Text('Ask questions about gum bleeding, whitening, dry mouth, or craving support.', style: TextStyle(color: Colors.grey, fontSize: 13)),
                            ],
                          ),
                        ),
                        const Icon(Icons.arrow_forward_ios_rounded, size: 18),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // AI Risk Report & Retake Assessment Card
                  ResponsiveCard(
                    padding: const EdgeInsets.all(20),
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => healthProvider.riskBreakdown != null
                            ? const ScoreScreen()
                            : const AssessmentScreen(),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.indigo.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: const Icon(Icons.analytics_outlined, color: Colors.indigo, size: 30),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                healthProvider.riskBreakdown != null ? 'AI Risk & Score Report' : 'Oral Health Assessment',
                                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              const Text('Run ML risk prediction or view your latest assessment summary.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                            ],
                          ),
                        ),
                        TextButton(
                          onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AssessmentScreen())),
                          child: const Text('Retake'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Cancer Self-Check Banner (available on ALL screen sizes including mobile)
                  InkWell(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OralCancerAwarenessScreen())),
                    borderRadius: BorderRadius.circular(24),
                    child: Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.teal.shade700, Colors.teal.shade400],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.2), shape: BoxShape.circle),
                            child: const Icon(Icons.health_and_safety, color: Colors.white, size: 32),
                          ),
                          const SizedBox(width: 16),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Oral Cancer Self-Check', style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold)),
                                SizedBox(height: 4),
                                Text('Learn early warning signs & preventative self-exam guides.', style: TextStyle(color: Colors.white70, fontSize: 12)),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right, color: Colors.white),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  // Community Recovery Stories Card (available on mobile & desktop)
                  ResponsiveCard(
                    padding: const EdgeInsets.all(18),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const CommunityStoriesScreen())),
                    child: const Row(
                      children: [
                        Icon(Icons.groups_rounded, color: Colors.teal, size: 28),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Community Stories', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                              SizedBox(height: 2),
                              Text('Explore & share peer recovery milestones.', style: TextStyle(color: Colors.grey, fontSize: 12)),
                            ],
                          ),
                        ),
                        Icon(Icons.chevron_right, color: Colors.grey),
                      ],
                    ),
                  ),
                ],
              );

              if (isDesktop) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(flex: 6, child: toothMapCard),
                    const SizedBox(width: 24),
                    Expanded(flex: 6, child: actionCardsColumn),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  toothMapCard,
                  const SizedBox(height: 20),
                  actionCardsColumn,
                ],
              );
            },
          ),
          const SizedBox(height: 32),
        ],
      ),
    );
  }

  Widget _buildStatMetricCard(BuildContext context, String title, String value, IconData icon, Color color) {
    final theme = Theme.of(context);
    return ResponsiveCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Icon(icon, color: color, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(title, style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickLogCard(
    BuildContext context,
    ThemeData theme,
    String title,
    String subtitle,
    IconData icon,
    Color color, {
    VoidCallback? onTap,
  }) {
    return ResponsiveCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Icon(icon, color: color),
              Icon(Icons.add_circle_outline, color: color, size: 20),
            ],
          ),
          const SizedBox(height: 12),
          Text(title, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: color, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
