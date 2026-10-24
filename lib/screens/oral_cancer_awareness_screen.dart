import 'package:flutter/material.dart';

class OralCancerAwarenessScreen extends StatefulWidget {
  const OralCancerAwarenessScreen({super.key});

  @override
  State<OralCancerAwarenessScreen> createState() => _OralCancerAwarenessScreenState();
}

class _OralCancerAwarenessScreenState extends State<OralCancerAwarenessScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  final List<Map<String, dynamic>> _steps = [
    {
      'title': 'The Importance of Early Detection',
      'icon': Icons.health_and_safety,
      'desc': 'Oral cancer is highly treatable when caught early. This quick self-exam takes only 2 minutes and can save your life.',
    },
    {
      'title': 'Step 1: Check Your Neck',
      'icon': Icons.accessibility_new,
      'desc': 'Feel both sides of your neck and under your lower jaw for any lumps, bumps, or tender areas.',
    },
    {
      'title': 'Step 2: Check Your Lips',
      'icon': Icons.face,
      'desc': 'Pull down your lower lip and look for sores or color changes. Repeat for your upper lip.',
    },
    {
      'title': 'Step 3: Check Your Cheeks',
      'icon': Icons.tag_faces,
      'desc': 'Use your fingers to pull your cheeks out and inspect the inner lining for red, white, or dark patches.',
    },
    {
      'title': 'Step 4: Check Your Tongue',
      'icon': Icons.record_voice_over,
      'desc': 'Stick out your tongue and inspect all sides. Look for swelling, ulcers, or unusual textures.',
    },
    {
      'title': 'Step 5: Check Roof & Floor',
      'icon': Icons.upload,
      'desc': 'Tilt your head back to check the roof of your mouth. Then touch your tongue to the roof to check the floor beneath it.',
    },
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentPage < _steps.length - 1) {
      _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOutCubic);
    } else {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Self-exam completed and logged! Great proactive job.'),
          backgroundColor: Theme.of(context).colorScheme.primary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Self-Exam Guide'),
        elevation: 0,
      ),
      body: Column(
        children: [
          // Animated Progress Bar
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            height: 6,
            width: double.infinity,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(color: theme.colorScheme.surface),
            child: FractionallySizedBox(
              widthFactor: (_currentPage + 1) / _steps.length,
              child: Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(8)),
                ),
              ),
            ),
          ),
          
          Expanded(
            child: PageView.builder(
              controller: _pageController,
              onPageChanged: (index) => setState(() => _currentPage = index),
              itemCount: _steps.length,
              itemBuilder: (context, index) {
                final step = _steps[index];
                return Padding(
                  padding: const EdgeInsets.all(32.0),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(32),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primary.withOpacity(0.1),
                          shape: BoxShape.circle,
                          border: Border.all(color: theme.colorScheme.primary.withOpacity(0.3), width: 2),
                        ),
                        child: Icon(step['icon'], size: 100, color: theme.colorScheme.primary),
                      ),
                      const SizedBox(height: 48),
                      Text(
                        step['title'],
                        style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 24),
                      Text(
                        step['desc'],
                        style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          
          // Navigation Footer
          Container(
            padding: const EdgeInsets.all(24.0),
            decoration: BoxDecoration(
              color: theme.scaffoldBackgroundColor,
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.onSurface.withOpacity(0.05),
                  offset: const Offset(0, -4),
                  blurRadius: 16,
                )
              ],
            ),
            child: SafeArea(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (_currentPage > 0)
                    TextButton(
                      onPressed: () => _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut),
                      child: const Text('Back'),
                    )
                  else
                    const SizedBox(width: 64),
                    
                  Row(
                    children: List.generate(
                      _steps.length,
                      (index) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: _currentPage == index ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: _currentPage == index ? theme.colorScheme.primary : theme.colorScheme.onSurface.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ),
                  
                  ElevatedButton(
                    onPressed: _nextPage,
                    child: Text(_currentPage == _steps.length - 1 ? 'Complete Exam' : 'Next Step'),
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
