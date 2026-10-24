import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/health_provider.dart';

class MoneySavedScreen extends StatefulWidget {
  const MoneySavedScreen({super.key});

  @override
  State<MoneySavedScreen> createState() => _MoneySavedScreenState();
}

class _MoneySavedScreenState extends State<MoneySavedScreen> {
  // Slider represents months in the future. 1 to 120 (10 years)
  double _projectedMonths = 12.0; 
  
  final double _dailySavings = 120.0; // 5 cigs * ₹24

  String _formatCurrency(double amount) {
    String s = amount.toStringAsFixed(2);
    if (amount >= 1000) {
      int commaIndex = s.length - 6; 
      if (commaIndex > 0) {
        s = '${s.substring(0, commaIndex)},${s.substring(commaIndex)}';
      }
    }
    return '₹$s';
  }

  String _getRewardTitle(double amount) {
    if (amount < 200) return 'A nice dinner out';
    if (amount < 800) return 'A new smartwatch';
    if (amount < 2000) return 'A weekend getaway';
    if (amount < 6000) return 'A luxury vacation';
    if (amount < 15000) return 'A down payment on a car';
    return 'A massive investment fund!';
  }

  IconData _getRewardIcon(double amount) {
    if (amount < 200) return Icons.restaurant;
    if (amount < 800) return Icons.watch;
    if (amount < 2000) return Icons.flight_takeoff;
    if (amount < 6000) return Icons.beach_access;
    if (amount < 15000) return Icons.directions_car;
    return Icons.account_balance;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthProvider = context.watch<HealthProvider>();
    final double actualCurrentSavings = healthProvider.moneySaved > 0 ? healthProvider.moneySaved : 1050.0;
    
    // Calculate projected amount
    final double projectedAmount = actualCurrentSavings + (_projectedMonths * 30 * _dailySavings);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Financial Projections'),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Current Savings (Animated Counter)
            Text('Money Saved So Far', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            Center(
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0, end: actualCurrentSavings), 
                duration: const Duration(milliseconds: 2500),
                curve: Curves.easeOutCubic,
                builder: (context, value, child) {
                  return Container(
                    padding: const EdgeInsets.all(32),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withOpacity(0.1),
                      shape: BoxShape.circle,
                      border: Border.all(color: theme.colorScheme.primary, width: 4),
                      boxShadow: [
                        BoxShadow(
                          color: theme.colorScheme.primary.withOpacity(0.2),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Text(
                      _formatCurrency(value),
                      style: theme.textTheme.displayMedium?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  );
                },
              ),
            ),
            
            const SizedBox(height: 64),
            
            // Financial Time Machine
            Text('Financial Time Machine', style: theme.textTheme.headlineMedium, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'Drag to project your savings over the next 10 years.',
              style: theme.textTheme.bodyMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            
            // The Slider
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: theme.colorScheme.primary,
                inactiveTrackColor: theme.colorScheme.primary.withOpacity(0.2),
                thumbColor: theme.colorScheme.primary,
                trackHeight: 12.0,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 16.0),
              ),
              child: Slider(
                value: _projectedMonths,
                min: 1,
                max: 120, // 10 years
                divisions: 119,
                label: _projectedMonths < 12 
                    ? '${_projectedMonths.toInt()} Months' 
                    : '${(_projectedMonths / 12).toStringAsFixed(1)} Years',
                onChanged: (value) => setState(() => _projectedMonths = value),
              ),
            ),
            
            const SizedBox(height: 16),
            
            // Projected Amount
            Text(
              'Projected Savings: ${_formatCurrency(projectedAmount)}',
              style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold, color: theme.colorScheme.primary),
              textAlign: TextAlign.center,
            ),
            
            const SizedBox(height: 48),
            
            // Reward Unlocker
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: theme.colorScheme.onSurface.withOpacity(0.1)),
              ),
              child: Column(
                children: [
                  Text('Reward Unlocked', style: theme.textTheme.titleMedium?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.5))),
                  const SizedBox(height: 16),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 400),
                    transitionBuilder: (child, animation) {
                      return ScaleTransition(
                        scale: CurvedAnimation(parent: animation, curve: Curves.elasticOut),
                        child: FadeTransition(opacity: animation, child: child),
                      );
                    },
                    child: Column(
                      key: ValueKey<double>(projectedAmount),
                      children: [
                        Icon(_getRewardIcon(projectedAmount), size: 80, color: theme.colorScheme.primary),
                        const SizedBox(height: 16),
                        Text(
                          _getRewardTitle(projectedAmount),
                          style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 48),
          ],
        ),
      ),
    );
  }
}
