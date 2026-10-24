import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/health_provider.dart';

class TimelineScreen extends StatefulWidget {
  const TimelineScreen({super.key});

  @override
  State<TimelineScreen> createState() => _TimelineScreenState();
}

class _TimelineScreenState extends State<TimelineScreen> {
  final List<Map<String, dynamic>> _milestones = [
    {'days': 0, 'label': '20 Minutes', 'desc': 'Heart rate and blood pressure drop.'},
    {'days': 0.5, 'label': '12 Hours', 'desc': 'Carbon monoxide levels in your blood drop to normal.'},
    {'days': 14, 'label': '2 Weeks', 'desc': 'Circulation improves and lung function increases.'},
    {'days': 30, 'label': '1 Month', 'desc': 'Gum bleeding starts to reduce.'},
    {'days': 90, 'label': '3 Months', 'desc': 'Coughing and shortness of breath decrease.'},
    {'days': 365, 'label': '1 Year', 'desc': 'Risk of coronary heart disease is half that of a smoker\'s.'},
    {'days': 1825, 'label': '5 Years', 'desc': 'Stroke risk is reduced to that of a non-smoker.'},
    {'days': 3650, 'label': '10 Years', 'desc': 'Oral cancer risk is halved.'},
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthProvider = context.watch<HealthProvider>();
    final int smokeFreeDays = healthProvider.smokeFreeDays;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Quit Smoking Timeline'),
        elevation: 0,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(24.0),
        itemCount: _milestones.length + 1,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Health Benefits Over Time',
                  style: theme.textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'See how your body recovers the longer you stay smoke-free.',
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(height: 32),
              ],
            );
          }
          
          final milestoneIndex = index - 1;
          final milestone = _milestones[milestoneIndex];
          // Calculate dynamically based on the global state!
          final bool isReached = smokeFreeDays >= milestone['days'];
          
          return TweenAnimationBuilder<double>(
            tween: Tween(begin: 0.0, end: 1.0),
            // Stagger the animation so they cascade down the screen
            duration: Duration(milliseconds: 400 + (milestoneIndex * 150)),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              return Transform.translate(
                offset: Offset(0, 50 * (1 - value)),
                child: Opacity(
                  opacity: value,
                  child: _buildTimelineNode(
                    theme,
                    milestone['label'],
                    milestone['desc'],
                    isReached,
                    isLast: milestoneIndex == _milestones.length - 1,
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildTimelineNode(ThemeData theme, String time, String desc, bool isReached, {required bool isLast}) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Column(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 600),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isReached ? theme.colorScheme.primary : theme.colorScheme.surface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isReached ? theme.colorScheme.primary : theme.colorScheme.onSurface.withOpacity(0.3),
                    width: 3,
                  ),
                  boxShadow: isReached ? [
                    BoxShadow(color: theme.colorScheme.primary.withOpacity(0.4), blurRadius: 12, spreadRadius: 3)
                  ] : null,
                ),
                child: isReached ? const Icon(Icons.check, size: 20, color: Colors.white) : null,
              ),
              if (!isLast)
                Expanded(
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 600),
                    width: 4,
                    color: isReached ? theme.colorScheme.primary : theme.colorScheme.onSurface.withOpacity(0.1),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 24),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 40.0, top: 4.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    time,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: isReached ? theme.colorScheme.primary : theme.colorScheme.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    desc,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(isReached ? 1.0 : 0.6),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
