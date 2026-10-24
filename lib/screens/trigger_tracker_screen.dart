import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TriggerTrackerScreen extends StatefulWidget {
  const TriggerTrackerScreen({super.key});

  @override
  State<TriggerTrackerScreen> createState() => _TriggerTrackerScreenState();
}

class _TriggerTrackerScreenState extends State<TriggerTrackerScreen> {
  final List<String> _triggers = ['Stress', 'Boredom', 'After Meals', 'Socializing', 'Driving', 'Waking Up', 'Drinking Coffee', 'Anxiety'];
  final Set<String> _selectedTriggers = {};

  @override
  void initState() {
    super.initState();
    _loadTriggers();
  }

  Future<void> _loadTriggers() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final savedList = prefs.getStringList('saved_triggers');
      if (savedList != null) {
        setState(() {
          _selectedTriggers.addAll(savedList);
        });
      }
    } catch (e) {
      debugPrint('Error loading triggers: $e');
    }
  }

  Future<void> _saveTriggersToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setStringList('saved_triggers', _selectedTriggers.toList());
    } catch (e) {
      debugPrint('Error saving triggers: $e');
    }
  }

  void _toggleTrigger(String trigger) {
    setState(() {
      if (_selectedTriggers.contains(trigger)) {
        _selectedTriggers.remove(trigger);
      } else {
        _selectedTriggers.add(trigger);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Trigger Tracker'),
        elevation: 0,
      ),
      body: Stack(
        children: [
          ListView(
            padding: const EdgeInsets.all(24.0),
            children: [
              Text('What triggered your craving?', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                'Select all that apply to help the AI identify your high-risk moments.',
                style: theme.textTheme.bodyMedium,
              ),
              const SizedBox(height: 24),
              
              // Dynamic Selection Visualizer
              AnimatedContainer(
                duration: const Duration(milliseconds: 400),
                padding: EdgeInsets.all(_selectedTriggers.isNotEmpty ? 16.0 : 0.0),
                decoration: BoxDecoration(
                  color: _selectedTriggers.isNotEmpty ? theme.colorScheme.primary.withValues(alpha: 0.1) : Colors.transparent,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: _selectedTriggers.isNotEmpty ? theme.colorScheme.primary.withValues(alpha: 0.3) : Colors.transparent,
                  ),
                ),
                child: AnimatedSize(
                  duration: const Duration(milliseconds: 300),
                  child: _selectedTriggers.isEmpty
                      ? const SizedBox(width: double.infinity, height: 0)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Selected Triggers:', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8.0,
                              runSpacing: 8.0,
                              children: _selectedTriggers.map((t) => Chip(
                                label: Text(t),
                                backgroundColor: theme.colorScheme.primary,
                                labelStyle: const TextStyle(color: Colors.white),
                                deleteIconColor: Colors.white,
                                onDeleted: () => _toggleTrigger(t),
                              )).toList(),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 32),
              
              Wrap(
                spacing: 12.0,
                runSpacing: 16.0,
                children: _triggers.map((trigger) {
                  final isSelected = _selectedTriggers.contains(trigger);
                  return _SquishyJellyChip(
                    label: trigger,
                    isSelected: isSelected,
                    onTap: () => _toggleTrigger(trigger),
                    theme: theme,
                  );
                }).toList(),
              ),
              const SizedBox(height: 120), // Padding for the sliding save button
            ],
          ),
          
          // Sliding Save Action
          AnimatedPositioned(
            duration: const Duration(milliseconds: 600),
            curve: Curves.elasticOut,
            bottom: _selectedTriggers.isNotEmpty ? 32 : -100,
            left: 24,
            right: 24,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 20),
                backgroundColor: theme.colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                elevation: 8,
              ),
              onPressed: () async {
                final nav = Navigator.of(context);
                final messenger = ScaffoldMessenger.of(context);
                await _saveTriggersToStorage();
                nav.pop();
                messenger.showSnackBar(
                  const SnackBar(content: Text('Triggers logged and saved successfully!')),
                );
              },
              child: const Text('Save Selected Triggers', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ),
          ),
        ],
      ),
    );
  }
}

class _SquishyJellyChip extends StatefulWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final ThemeData theme;

  const _SquishyJellyChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
    required this.theme,
  });

  @override
  State<_SquishyJellyChip> createState() => _SquishyJellyChipState();
}

class _SquishyJellyChipState extends State<_SquishyJellyChip> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.85).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic)
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    _controller.forward().then((_) => _controller.reverse());
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: _handleTap,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          decoration: BoxDecoration(
            color: widget.isSelected ? widget.theme.colorScheme.primary : widget.theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
              color: widget.isSelected ? widget.theme.colorScheme.primary : widget.theme.colorScheme.onSurface.withValues(alpha: 0.2),
              width: 2,
            ),
            boxShadow: widget.isSelected ? [
              BoxShadow(color: widget.theme.colorScheme.primary.withValues(alpha: 0.4), blurRadius: 8, spreadRadius: 1)
            ] : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.isSelected) ...[
                const Icon(Icons.check, size: 18, color: Colors.white),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  color: widget.isSelected ? Colors.white : widget.theme.colorScheme.onSurface,
                  fontWeight: widget.isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
