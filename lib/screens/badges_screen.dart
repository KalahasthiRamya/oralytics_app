import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/health_provider.dart';

class BadgesScreen extends StatefulWidget {
  const BadgesScreen({super.key});

  @override
  State<BadgesScreen> createState() => _BadgesScreenState();
}

class _BadgesScreenState extends State<BadgesScreen> with TickerProviderStateMixin {
  late AnimationController _gridController;

  @override
  void initState() {
    super.initState();
    _gridController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _gridController.forward();
    });
  }

  @override
  void dispose() {
    _gridController.dispose();
    super.dispose();
  }

  Animation<double> _getGridAnimation(int index, int total) {
    final start = (index / total) * 0.7;
    final end = start + 0.3;
    return Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _gridController,
        curve: Interval(start, end, curve: Curves.elasticOut),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final health = Provider.of<HealthProvider>(context);
    
    final List<Map<String, dynamic>> badgesList = [
      {'title': 'First Brush', 'icon': Icons.brush, 'earned': true},
      {'title': 'Floss Master', 'icon': Icons.line_style, 'earned': true},
      {'title': '7-Day Streak', 'icon': Icons.local_fire_department, 'earned': health.smokeFreeDays >= 7 || health.alcoholFreeDays >= 7},
      {'title': 'Perfect Week', 'icon': Icons.star, 'earned': health.hydrationStreak >= 7},
      {'title': 'Sugar Free', 'icon': Icons.no_food, 'earned': false},
      {'title': 'Dentist Pro', 'icon': Icons.medical_services, 'earned': health.oralHealthScore >= 90},
      {'title': 'Night Guard', 'icon': Icons.shield_moon, 'earned': false},
      {'title': 'Early Bird', 'icon': Icons.wb_sunny, 'earned': false},
    ];

    final earnedCount = badgesList.where((b) => b['earned']).length;
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Achievements'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(24.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _buildStatColumn('Earned', earnedCount, theme.colorScheme.primary),
                _buildStatColumn('Locked', badgesList.length - earnedCount, Colors.grey),
                _buildStatColumn('Total', badgesList.length, theme.colorScheme.secondary),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(24.0),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
                childAspectRatio: 1,
              ),
              itemCount: badgesList.length,
              itemBuilder: (context, index) {
                final badge = badgesList[index];
                return ScaleTransition(
                  scale: _getGridAnimation(index, badgesList.length),
                  child: _BadgeCard(
                    title: badge['title'],
                    icon: badge['icon'],
                    earned: badge['earned'],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatColumn(String label, int value, Color color) {
    return Column(
      children: [
        TweenAnimationBuilder<int>(
          tween: IntTween(begin: 0, end: value),
          duration: const Duration(seconds: 1),
          curve: Curves.easeOut,
          builder: (context, val, child) {
            return Text(
              val.toString(),
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color,
              ),
            );
          },
        ),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    );
  }
}

class _BadgeCard extends StatefulWidget {
  final String title;
  final IconData icon;
  final bool earned;

  const _BadgeCard({
    required this.title,
    required this.icon,
    required this.earned,
  });

  @override
  State<_BadgeCard> createState() => _BadgeCardState();
}

class _BadgeCardState extends State<_BadgeCard> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scale = Tween<double>(begin: 1.0, end: 0.9).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut)
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return GestureDetector(
      onTapDown: (_) {
        if (widget.earned) _controller.forward();
      },
      onTapUp: (_) {
        if (widget.earned) {
          _controller.reverse();
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('You earned: ${widget.title}!')),
          );
        }
      },
      onTapCancel: () {
        if (widget.earned) _controller.reverse();
      },
      child: ScaleTransition(
        scale: _scale,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          decoration: BoxDecoration(
            color: widget.earned ? theme.colorScheme.primary.withOpacity(0.1) : theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: widget.earned ? theme.colorScheme.primary.withOpacity(0.5) : theme.colorScheme.outline.withOpacity(0.2),
              width: widget.earned ? 2 : 1,
            ),
            boxShadow: [
              if (widget.earned)
                BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.2),
                  blurRadius: 15,
                  spreadRadius: 2,
                )
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                widget.icon,
                size: 48,
                color: widget.earned ? theme.colorScheme.primary : theme.colorScheme.onSurface.withOpacity(0.3),
              ),
              const SizedBox(height: 12),
              Text(
                widget.title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: widget.earned ? theme.colorScheme.primary : theme.colorScheme.onSurface.withOpacity(0.4),
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
