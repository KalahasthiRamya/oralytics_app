import 'package:flutter/material.dart';

class LegalInfoScreen extends StatefulWidget {
  const LegalInfoScreen({super.key});

  @override
  State<LegalInfoScreen> createState() => _LegalInfoScreenState();
}

class _LegalInfoScreenState extends State<LegalInfoScreen> with TickerProviderStateMixin {
  late AnimationController _listController;
  final int _itemCount = 3;

  @override
  void initState() {
    super.initState();
    _listController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    
    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) _listController.forward();
    });
  }

  @override
  void dispose() {
    _listController.dispose();
    super.dispose();
  }

  Animation<Offset> _getSlideAnimation(int index) {
    final start = (index / _itemCount) * 0.6;
    final end = start + 0.4;
    return Tween<Offset>(begin: const Offset(0, 0.5), end: Offset.zero).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  Animation<double> _getFadeAnimation(int index) {
    final start = (index / _itemCount) * 0.6;
    final end = start + 0.4;
    return Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _listController,
        curve: Interval(start, end, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Legal & Support'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(24.0),
        children: [
          _buildAnimatedItem(0, _LegalTile(
            theme: theme,
            icon: Icons.description,
            title: 'Terms & Conditions',
            subtitle: 'Read our usage terms.',
          )),
          const SizedBox(height: 16),
          _buildAnimatedItem(1, _LegalTile(
            theme: theme,
            icon: Icons.help_outline,
            title: 'FAQ',
            subtitle: 'Frequently asked questions.',
          )),
          const SizedBox(height: 16),
          _buildAnimatedItem(2, _LegalTile(
            theme: theme,
            icon: Icons.feedback,
            title: 'App Feedback',
            subtitle: 'Help us improve Oralytics.',
          )),
        ],
      ),
    );
  }

  Widget _buildAnimatedItem(int index, Widget child) {
    return SlideTransition(
      position: _getSlideAnimation(index),
      child: FadeTransition(
        opacity: _getFadeAnimation(index),
        child: child,
      ),
    );
  }
}

class _LegalTile extends StatefulWidget {
  final ThemeData theme;
  final IconData icon;
  final String title;
  final String subtitle;

  const _LegalTile({
    required this.theme,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  @override
  State<_LegalTile> createState() => _LegalTileState();
}

class _LegalTileState extends State<_LegalTile> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => setState(() => _isPressed = true),
      onTapUp: (_) {
        setState(() => _isPressed = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opened ${widget.title}')),
        );
      },
      onTapCancel: () => setState(() => _isPressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: _isPressed ? widget.theme.colorScheme.primary.withOpacity(0.05) : widget.theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: _isPressed ? widget.theme.colorScheme.primary.withOpacity(0.3) : widget.theme.colorScheme.outline.withOpacity(0.1),
          ),
          boxShadow: [
            if (_isPressed)
              BoxShadow(
                color: widget.theme.colorScheme.primary.withOpacity(0.1),
                blurRadius: 8,
                offset: const Offset(0, 4),
              )
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: widget.theme.colorScheme.primary.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(widget.icon, color: widget.theme.colorScheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.title, style: widget.theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text(widget.subtitle, style: widget.theme.textTheme.bodyMedium),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: widget.theme.colorScheme.onSurface.withOpacity(0.4)),
          ],
        ),
      ),
    );
  }
}
