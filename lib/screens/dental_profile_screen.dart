import 'package:flutter/material.dart';
import '../widgets/interactive_tooth_map.dart';
import '../services/api_service.dart';

class DentalProfileScreen extends StatefulWidget {
  const DentalProfileScreen({super.key});

  @override
  State<DentalProfileScreen> createState() => _DentalProfileScreenState();
}

class _DentalProfileScreenState extends State<DentalProfileScreen> with TickerProviderStateMixin {
  int _issuesCount = 0;
  int _saveState = 0; // 0 = Normal, 1 = Loading, 2 = Success
  bool _startTextAnim = false;

  late AnimationController _mapController;
  late Animation<double> _mapScale;

  @override
  void initState() {
    super.initState();
    
    _mapController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    );
    _mapScale = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _mapController, curve: Curves.elasticOut)
    );

    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() => _startTextAnim = true);
        _mapController.forward();
      }
    });
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _onToothStatusChanged(int toothId, ToothStatus status) {
    setState(() {
      if (status != ToothStatus.healthy && status != ToothStatus.missing) {
        _issuesCount++;
      } else if (status == ToothStatus.healthy) {
        if (_issuesCount > 0) _issuesCount--;
      }
    });
  }

  void _saveClinicalData() async {
    if (_saveState == 0) {
      setState(() => _saveState = 1); // Loading
      
      final res = await ApiService.saveDentalProfile({
        'reportedIssuesCount': _issuesCount,
        'teethStatusSummary': _issuesCount > 0 ? 'Needs Attention' : 'Healthy',
        'updatedAt': DateTime.now().toIso8601String(),
      });
      
      if (!mounted) return;

      if (res['success'] == true) {
        setState(() => _saveState = 2); // Success
        await Future.delayed(const Duration(milliseconds: 800));
        
        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _issuesCount > 0 
                  ? 'Saved! Our AI will analyze your $_issuesCount reported issue(s).'
                  : 'Saved! Your teeth are looking healthy.'
              ),
              backgroundColor: Theme.of(context).colorScheme.primary,
            ),
          );
        }
      } else {
        setState(() => _saveState = 0);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res['message'] ?? 'Failed to save dental profile. Please check your connection.'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    return Scaffold(
      appBar: AppBar(
        title: const Text('Clinical Intake Form'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildAnimatedText(
              'Interactive Dental Map',
              theme.textTheme.headlineMedium,
              0,
            ),
            const SizedBox(height: 8),
            _buildAnimatedText(
              'Please tap on any teeth where you are experiencing pain, sensitivity, or bleeding. This data helps our AI customize your recovery plan.',
              theme.textTheme.bodyMedium,
              1,
            ),
            const SizedBox(height: 32),
            
            // The Premium Interactive Tooth Map Component
            Center(
              child: ScaleTransition(
                scale: _mapScale,
                child: InteractiveToothMap(
                  onToothStatusChanged: _onToothStatusChanged,
                ),
              ),
            ),
            
            const SizedBox(height: 48),
            
            Center(
              child: GestureDetector(
                onTap: _saveState == 0 ? _saveClinicalData : null,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 400),
                  curve: Curves.easeInOutBack,
                  height: 56,
                  width: _saveState == 0 ? double.infinity : 56,
                  decoration: BoxDecoration(
                    color: _saveState == 2 ? Colors.green : theme.colorScheme.primary,
                    borderRadius: BorderRadius.circular(_saveState == 0 ? 16 : 28),
                    boxShadow: [
                      BoxShadow(
                        color: (_saveState == 2 ? Colors.green : theme.colorScheme.primary).withOpacity(0.4),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      )
                    ],
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (child, animation) => ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                        child: child,
                      ),
                      child: _getSaveIconContent(),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 48), // Padding for scrolling
          ],
        ),
      ),
    );
  }

  Widget _getSaveIconContent() {
    switch (_saveState) {
      case 1:
        return const SizedBox(
          key: ValueKey<int>(1),
          width: 24,
          height: 24,
          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 3),
        );
      case 2:
        return const Icon(
          Icons.check,
          key: ValueKey<int>(2),
          color: Colors.white,
          size: 32,
        );
      default:
        return const Row(
          key: ValueKey<int>(0),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.save, color: Colors.white),
            SizedBox(width: 8),
            Text(
              'Save Clinical Data',
              style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        );
    }
  }

  Widget _buildAnimatedText(String text, TextStyle? style, int index) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: _startTextAnim ? 1.0 : 0.0),
      duration: Duration(milliseconds: 600 + (index * 200)),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(
            opacity: value,
            child: child,
          ),
        );
      },
      child: Text(text, style: style),
    );
  }
}
