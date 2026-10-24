import 'package:flutter/material.dart';

class RelapsePreventionScreen extends StatefulWidget {
  const RelapsePreventionScreen({super.key});

  @override
  State<RelapsePreventionScreen> createState() => _RelapsePreventionScreenState();
}

class _RelapsePreventionScreenState extends State<RelapsePreventionScreen> with SingleTickerProviderStateMixin {
  late AnimationController _sirenController;
  late Animation<Color?> _sirenColorAnimation;
  bool _isSosActive = false;

  final List<Map<String, dynamic>> _strategies = [
    {
      'title': 'The 4 D\'s',
      'desc': 'Delay for 10 minutes, Deep breathe, Drink water, Do something else.',
      'icon': Icons.rule,
      'isExpanded': false,
    },
    {
      'title': 'Identify Triggers',
      'desc': 'Use the Trigger Tracker to find out what causes your cravings so you can avoid them.',
      'icon': Icons.radar,
      'isExpanded': false,
    },
    {
      'title': 'Oral Substitutes',
      'desc': 'Chew sugar-free gum, munch on carrot sticks, or hold a cinnamon stick.',
      'icon': Icons.tips_and_updates,
      'isExpanded': false,
    },
  ];

  @override
  void initState() {
    super.initState();
    _sirenController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _sirenColorAnimation = ColorTween(
      begin: Colors.transparent,
      end: Colors.red.withOpacity(0.3),
    ).animate(CurvedAnimation(parent: _sirenController, curve: Curves.easeInOut));
    
    _sirenController.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _sirenController.reverse();
      } else if (status == AnimationStatus.dismissed && _isSosActive) {
        _sirenController.forward();
      }
    });
  }

  @override
  void dispose() {
    _sirenController.dispose();
    super.dispose();
  }

  void _toggleSos() {
    setState(() {
      _isSosActive = !_isSosActive;
      if (_isSosActive) {
        _sirenController.forward();
      } else {
        _sirenController.stop();
        _sirenController.animateBack(0.0);
      }
    });
  }

  void _toggleExpand(int index) {
    setState(() {
      _strategies[index]['isExpanded'] = !_strategies[index]['isExpanded'];
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return AnimatedBuilder(
      animation: _sirenColorAnimation,
      builder: (context, child) {
        return Scaffold(
          backgroundColor: _isSosActive ? _sirenColorAnimation.value : theme.colorScheme.background,
          appBar: AppBar(
            title: const Text('Relapse Prevention'),
            elevation: 0,
            backgroundColor: Colors.transparent,
          ),
          body: child,
        );
      },
      child: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(24.0),
            children: [
              Text('Strategies for Success', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Tap a strategy to reveal techniques for when cravings hit hard.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 32),
              
              ...List.generate(_strategies.length, (index) {
                final strategy = _strategies[index];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 16.0),
                  child: Card(
                    elevation: strategy['isExpanded'] ? 8 : 2,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                    child: InkWell(
                      onTap: () => _toggleExpand(index),
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(20.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: theme.colorScheme.secondary.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(strategy['icon'], color: theme.colorScheme.secondary, size: 28),
                                ),
                                const SizedBox(width: 16),
                                Expanded(child: Text(strategy['title'], style: theme.textTheme.titleLarge)),
                                AnimatedRotation(
                                  turns: strategy['isExpanded'] ? 0.5 : 0.0,
                                  duration: const Duration(milliseconds: 300),
                                  child: const Icon(Icons.expand_more),
                                ),
                              ],
                            ),
                            AnimatedCrossFade(
                              firstChild: const SizedBox(width: double.infinity, height: 0),
                              secondChild: Padding(
                                padding: const EdgeInsets.only(top: 16.0, left: 60),
                                child: Text(strategy['desc'], style: theme.textTheme.bodyLarge),
                              ),
                              crossFadeState: strategy['isExpanded'] ? CrossFadeState.showSecond : CrossFadeState.showFirst,
                              duration: const Duration(milliseconds: 300),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }),
              const SizedBox(height: 120), // Padding for the SOS button
            ],
          ),
          
          Positioned(
            bottom: 32,
            left: 24,
            right: 24,
            child: GestureDetector(
              onTap: _toggleSos,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                height: 80,
                decoration: BoxDecoration(
                  color: _isSosActive ? Colors.red : theme.colorScheme.error,
                  borderRadius: BorderRadius.circular(40),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.withOpacity(_isSosActive ? 0.8 : 0.3),
                      blurRadius: _isSosActive ? 30 : 10,
                      spreadRadius: _isSosActive ? 10 : 2,
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut), 
                        child: child,
                      ),
                      child: Icon(
                        _isSosActive ? Icons.warning_amber_rounded : Icons.phone_in_talk,
                        key: ValueKey<bool>(_isSosActive),
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      _isSosActive ? 'CALLING SUPPORT...' : 'S.O.S. EMERGENCY',
                      style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
