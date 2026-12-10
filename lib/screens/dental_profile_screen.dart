import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/user_provider.dart';
import '../widgets/interactive_tooth_map.dart';
import '../services/api_service.dart';

class DentalProfileScreen extends StatefulWidget {
  const DentalProfileScreen({super.key});

  @override
  State<DentalProfileScreen> createState() => _DentalProfileScreenState();
}

class _DentalProfileScreenState extends State<DentalProfileScreen> with TickerProviderStateMixin {
  Map<int, ToothStatus> _teethStatuses = {};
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
      CurvedAnimation(parent: _mapController, curve: Curves.elasticOut),
    );

    _loadRemoteDentalProfile();

    Future.delayed(const Duration(milliseconds: 100), () {
      if (mounted) {
        setState(() => _startTextAnim = true);
        _mapController.forward();
      }
    });
  }

  Future<void> _loadRemoteDentalProfile() async {
    try {
      final res = await ApiService.getProfile();
      if (!mounted) return;
      final dentalProfile = res['data']?['dentalProfile'];
      if (dentalProfile is Map) {
        final rawTeeth = dentalProfile['teethStatuses'];
        final Map<int, ToothStatus> parsed = {};
        if (rawTeeth is Map) {
          rawTeeth.forEach((key, value) {
            final idx = int.tryParse(key.toString());
            if (idx != null) {
              if (value is String) {
                final match = ToothStatus.values.where((s) => s.name == value);
                if (match.isNotEmpty && match.first != ToothStatus.healthy) {
                  parsed[idx] = match.first;
                }
              } else if (value is int && value >= 0 && value < ToothStatus.values.length) {
                final status = ToothStatus.values[value];
                if (status != ToothStatus.healthy) {
                  parsed[idx] = status;
                }
              }
            }
          });
        }
        setState(() {
          _teethStatuses = parsed;
          _issuesCount = _countIssues(parsed);
        });
      }
    } catch (e) {
      debugPrint('Failed to load remote dental profile: $e');
    }
  }

  int _countIssues(Map<int, ToothStatus> map) {
    return map.values.where((s) => s == ToothStatus.pain || s == ToothStatus.bleeding).length;
  }

  @override
  void dispose() {
    _mapController.dispose();
    super.dispose();
  }

  void _onMapChanged(Map<int, ToothStatus> updatedMap) {
    setState(() {
      _teethStatuses = updatedMap;
      _issuesCount = _countIssues(updatedMap);
    });
  }

  void _saveClinicalData() async {
    if (_saveState == 0) {
      setState(() => _saveState = 1); // Loading

      final Map<String, String> serializedTeeth = {};
      _teethStatuses.forEach((toothIdx, status) {
        if (status != ToothStatus.healthy) {
          serializedTeeth[toothIdx.toString()] = status.name;
        }
      });

      final res = await ApiService.saveDentalProfile({
        'teethStatuses': serializedTeeth,
        'reportedIssuesCount': _issuesCount,
        'missingTeethCount': _teethStatuses.values.where((s) => s == ToothStatus.missing).length,
        'teethStatusSummary': _issuesCount > 0 ? 'Needs Attention' : 'Healthy',
        'updatedAt': DateTime.now().toIso8601String(),
      });

      if (!mounted) return;

      if (res['success'] == true) {
        await context.read<UserProvider>().fetchProfile();
        if (!mounted) return;
        setState(() => _saveState = 2); // Success
        await Future.delayed(const Duration(milliseconds: 800));

        if (mounted) {
          Navigator.of(context).pop();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                _issuesCount > 0
                    ? 'Saved! Our AI will analyze your $_issuesCount reported issue(s).'
                    : 'Saved! Your teeth map has been persisted.',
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
                  userId: context.watch<UserProvider>().uid,
                  initialStatuses: _teethStatuses,
                  onMapChanged: _onMapChanged,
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
