import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/health_provider.dart';

class AnalyticsScreen extends StatefulWidget {
  final DateTime? currentDateOverride;

  const AnalyticsScreen({super.key, this.currentDateOverride});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> with SingleTickerProviderStateMixin {
  int _selectedTimeRange = 0; // 0 = 7 Days, 1 = 30 Days, 2 = 90 Days
  int _selectedMetricTab = 0; // 0 = Smoking, 1 = Alcohol, 2 = Water, 3 = Brushing
  int _selectedBarIndex = 6; // Selected bar for interactive inspection (defaults to Today)
  double _simulatedCigaretteReduction = 2.0; // Interactive Simulator Slider value

  late AnimationController _ringController;
  late Animation<double> _ringAnimation;

  @override
  void initState() {
    super.initState();
    _ringController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _ringAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _ringController, curve: Curves.easeOutCubic),
    );
    _ringController.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<HealthProvider>().fetchWeeklyReport();
      }
    });
  }

  @override
  void dispose() {
    _ringController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final healthProvider = context.watch<HealthProvider>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Interactive Progress & Insights'),
        centerTitle: true,
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Interactive Time-Range Selector
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.5),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  _buildTimeRangeTab(0, '7 Days', theme),
                  _buildTimeRangeTab(1, '30 Days', theme),
                  _buildTimeRangeTab(2, '90 Days', theme),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Interactive Health Score Ring Gauge
            _buildInteractiveScoreRing(theme, healthProvider),
            const SizedBox(height: 28),

            // Interactive Habit Metric Selector Tabs
            Text('Habit Trends Visualizer', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _buildMetricChip(0, '🚬 Smoking', Colors.orange, theme),
                  const SizedBox(width: 8),
                  _buildMetricChip(1, '🍷 Alcohol', Colors.purple, theme),
                  const SizedBox(width: 8),
                  _buildMetricChip(2, '💧 Hydration', Colors.blue, theme),
                  const SizedBox(width: 8),
                  _buildMetricChip(3, '🪥 Brushing', Colors.teal, theme),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Interactive Touch Bar Chart
            _buildInteractiveBarChart(theme, healthProvider),
            const SizedBox(height: 28),

            // Interactive Habit Reduction Simulator Slider
            _buildInteractiveSimulatorCard(theme, healthProvider),
            const SizedBox(height: 28),

            // Live Backend Weekly Summary (if synced)
            if (healthProvider.weeklyReport != null) ...[
              _buildWeeklyBackendSummaryCard(theme, healthProvider.weeklyReport!),
              const SizedBox(height: 28),
            ],

            // Interactive Milestones & Badges
            Text('Milestone Progress', style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            _buildMilestonesGrid(theme, healthProvider),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeRangeTab(int index, String label, ThemeData theme) {
    final isSelected = _selectedTimeRange == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() {
          _selectedTimeRange = index;
          _selectedBarIndex = index == 0 ? 6 : 5;
        }),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? theme.colorScheme.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
              color: isSelected ? theme.colorScheme.onPrimary : theme.colorScheme.onSurface.withOpacity(0.7),
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMetricChip(int index, String label, Color color, ThemeData theme) {
    final isSelected = _selectedMetricTab == index;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() {
        _selectedMetricTab = index;
        _selectedBarIndex = _selectedTimeRange == 0 ? 6 : 5;
      }),
      selectedColor: color.withOpacity(0.2),
      side: BorderSide(color: isSelected ? color : theme.colorScheme.outlineVariant),
      labelStyle: TextStyle(
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? color : theme.colorScheme.onSurface,
      ),
    );
  }

  Widget _buildInteractiveScoreRing(ThemeData theme, HealthProvider healthProvider) {
    final score = healthProvider.oralHealthScore;
    final color = score >= 80 ? Colors.teal : (score >= 60 ? Colors.orange : Colors.red);

    return AnimatedBuilder(
      animation: _ringAnimation,
      builder: (context, child) {
        final animatedScore = (score * _ringAnimation.value).round();
        return Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: theme.colorScheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: theme.shadowColor.withOpacity(0.04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              )
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Oral Health Index', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                      Text('Based on baseline assessment & habit progress', style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.6))),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      score >= 80 ? 'EXCELLENT' : (score >= 60 ? 'FAIR' : 'NEEDS CARE'),
                      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 170,
                    height: 170,
                    child: CustomPaint(
                      painter: _RadialRingPainter(
                        progress: (animatedScore / 100).clamp(0.0, 1.0),
                        color: color,
                        backgroundColor: theme.colorScheme.surfaceContainerHighest,
                      ),
                    ),
                  ),
                  Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$animatedScore',
                        style: theme.textTheme.displayLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: color,
                        ),
                      ),
                      Text(
                        'Out of 100',
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.6)),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildRingStat('Est. Gum Health', '${(score * 0.9).round()}%', Colors.teal, theme),
                  _buildRingStat('Est. Enamel Clarity', '${(score * 0.85).round()}%', Colors.blue, theme),
                  _buildRingStat('Est. Saliva Buffer', '${(score * 0.95).round()}%', Colors.purple, theme),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                '*Sub-scores are estimates derived from baseline assessment, not clinical diagnostic measurements.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurface.withOpacity(0.55),
                  fontSize: 10,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRingStat(String label, String val, Color color, ThemeData theme) {
    return Column(
      children: [
        Text(val, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold, color: color)),
        const SizedBox(height: 2),
        Text(label, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.6))),
      ],
    );
  }

  List<String> _getTimeRangeLabels() {
    switch (_selectedTimeRange) {
      case 0:
        return _getSevenDayLabels();
      case 1:
        return ['Wk 1', 'Wk 2', 'Wk 3', 'Wk 4', 'Wk 5', 'Current'];
      case 2:
        return ['M-3', 'M-2.5', 'M-2', 'M-1.5', 'M-1', 'Recent'];
      default:
        return _getSevenDayLabels();
    }
  }

  List<String> _getSevenDayLabels() {
    const weekdayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final now = widget.currentDateOverride ?? DateTime.now();
    final labels = <String>[];
    for (int i = 6; i >= 1; i--) {
      final pastDate = now.subtract(Duration(days: i));
      labels.add(weekdayNames[pastDate.weekday - 1]);
    }
    labels.add('Today');
    return labels;
  }

  Widget _buildInteractiveBarChart(ThemeData theme, HealthProvider healthProvider) {
    final days = _getTimeRangeLabels();
    final data = _getChartDataForSelectedMetric(healthProvider);
    final color = _getMetricColor();

    final timeRangeTitle = _selectedTimeRange == 0
        ? '7 Days Trend'
        : (_selectedTimeRange == 1 ? '30 Days Aggregated' : '90 Days Lifetime Trend');

    // For 30- and 90-day views, render truthful insufficient historical data state
    if (_selectedTimeRange != 0) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: theme.colorScheme.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  timeRangeTitle,
                  style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: color),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.amber.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.amber.shade700.withOpacity(0.3)),
                  ),
                  child: Text(
                    'No Long-Term History',
                    style: TextStyle(color: Colors.amber.shade900, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.35),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.outlineVariant),
              ),
              child: Column(
                children: [
                  Icon(Icons.history_toggle_off_rounded, size: 44, color: theme.colorScheme.primary),
                  const SizedBox(height: 12),
                  Text(
                    'Insufficient Historical Data',
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Long-term ${_selectedTimeRange == 1 ? '30-day' : '90-day'} analytics require consistent daily logs over multiple weeks. Continue logging daily to build verified trendlines.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.7)),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Verified records available: Today only',
                      style: TextStyle(
                        color: theme.colorScheme.primary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    if (_selectedBarIndex >= data.length) {
      _selectedBarIndex = data.length - 1;
    }

    final selectedVal = data[_selectedBarIndex];
    final selectedDay = days[_selectedBarIndex];

    final availableVals = data.whereType<double>().toList();
    final double maxVal = availableVals.isEmpty ? 0.0 : availableVals.reduce((a, b) => a > b ? a : b);
    final double effectiveMax = maxVal == 0.0 ? 1.0 : maxVal;

    String headerText;
    if (selectedVal == null) {
      headerText = '$selectedDay ($timeRangeTitle): Unavailable (No log recorded)';
    } else {
      final formattedVal = selectedVal.truncateToDouble() == selectedVal
          ? selectedVal.toInt().toString()
          : selectedVal.toStringAsFixed(1);
      final suffix = _selectedBarIndex == data.length - 1 ? ' (Recorded today)' : ' (Recorded)';
      headerText = '$selectedDay ($timeRangeTitle): $formattedVal ${_getMetricUnit()}$suffix';
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  headerText,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: selectedVal != null ? color : theme.colorScheme.onSurface.withOpacity(0.8),
                  ),
                ),
              ),
              Text(
                'Tap bars to inspect',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.5)),
              ),
            ],
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 160,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: List.generate(data.length, (i) {
                final val = data[i];
                final isSelected = _selectedBarIndex == i;
                final bool isMissing = val == null;
                final bool isZero = val == 0.0;
                final heightFactor = isMissing
                    ? 0.14
                    : (isZero ? 0.08 : (val / (effectiveMax * 1.2)).clamp(0.15, 1.0));

                return GestureDetector(
                  onTap: () => setState(() => _selectedBarIndex = i),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      if (isSelected)
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: isMissing ? theme.colorScheme.surfaceContainerHighest : color,
                            borderRadius: BorderRadius.circular(8),
                            border: isMissing ? Border.all(color: theme.colorScheme.outlineVariant) : null,
                          ),
                          child: Text(
                            isMissing
                                ? 'No data'
                                : (val.truncateToDouble() == val ? val.toInt().toString() : val.toStringAsFixed(1)),
                            style: TextStyle(
                              color: isMissing ? theme.colorScheme.onSurface.withOpacity(0.8) : Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      const SizedBox(height: 4),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: isSelected ? 26 : 20,
                        height: 110 * heightFactor,
                        decoration: BoxDecoration(
                          color: isMissing
                              ? theme.colorScheme.surfaceContainerHighest.withOpacity(0.5)
                              : (isSelected ? color : color.withOpacity(0.4)),
                          borderRadius: BorderRadius.circular(isMissing ? 6 : 8),
                          border: isMissing
                              ? Border.all(
                                  color: isSelected ? color : theme.colorScheme.outlineVariant,
                                  width: isSelected ? 1.5 : 1.0,
                                )
                              : null,
                          boxShadow: isSelected && !isMissing
                              ? [BoxShadow(color: color.withOpacity(0.4), blurRadius: 8, offset: const Offset(0, 4))]
                              : null,
                        ),
                        child: isMissing
                            ? Center(
                                child: Text(
                                  '-',
                                  style: TextStyle(
                                    color: theme.colorScheme.onSurface.withOpacity(0.4),
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        days[i],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          color: isSelected ? color : theme.colorScheme.onSurface.withOpacity(0.6),
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
          const SizedBox(height: 16),
          // Informative data integrity footer note
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest.withOpacity(0.3),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 14, color: theme.colorScheme.onSurface.withOpacity(0.6)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Today displays verified live log. Prior days without recorded entries are marked unavailable.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurface.withOpacity(0.6),
                      fontSize: 10,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<double?> _getChartDataForSelectedMetric(HealthProvider hp) {
    if (_selectedTimeRange != 0) {
      return List<double?>.filled(6, null);
    }

    final todayValue = _getTodayMetricValue(hp);
    return [null, null, null, null, null, null, todayValue];
  }

  double _getTodayMetricValue(HealthProvider hp) {
    switch (_selectedMetricTab) {
      case 0:
        return hp.todayCigarettes.toDouble();
      case 1:
        return hp.todayDrinks.toDouble();
      case 2:
        return hp.todayWaterLiters;
      case 3:
        return ((hp.morningBrushed ? 1 : 0) + (hp.nightBrushed ? 1 : 0)).toDouble();
      default:
        return 0.0;
    }
  }

  Color _getMetricColor() {
    switch (_selectedMetricTab) {
      case 0:
        return Colors.orange.shade700;
      case 1:
        return Colors.purple.shade600;
      case 2:
        return Colors.blue.shade600;
      case 3:
        return Colors.teal.shade700;
      default:
        return Colors.teal;
    }
  }

  String _getMetricUnit() {
    switch (_selectedMetricTab) {
      case 0:
        return 'cigarettes';
      case 1:
        return 'drinks';
      case 2:
        return 'liters';
      case 3:
        return 'sessions';
      default:
        return '';
    }
  }

  Widget _buildInteractiveSimulatorCard(ThemeData theme, HealthProvider healthProvider) {
    final scoreBoost = (_simulatedCigaretteReduction * 4.5).round();
    final monthlySavings = (_simulatedCigaretteReduction * 15 * 30).round();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [theme.colorScheme.primaryContainer.withOpacity(0.6), theme.colorScheme.surface],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.primary.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.tune, color: theme.colorScheme.primary),
              const SizedBox(width: 10),
              Text(
                'Interactive Habit Reduction Simulator',
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Drag the slider to project health score boost & monthly money saved:',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.7)),
          ),
          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Reduce ${_simulatedCigaretteReduction.round()} cigarettes/day', style: const TextStyle(fontWeight: FontWeight.bold)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('+$scoreBoost Score Points', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          Slider(
            value: _simulatedCigaretteReduction,
            min: 1.0,
            max: 10.0,
            divisions: 9,
            activeColor: theme.colorScheme.primary,
            onChanged: (val) => setState(() => _simulatedCigaretteReduction = val),
          ),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildSimResult('Monthly Savings', '\$$monthlySavings', Colors.green.shade700, theme),
              _buildSimResult('Microvascular Flow', '+$scoreBoost%', Colors.teal, theme),
              _buildSimResult('Enamel Defense', 'High', Colors.blue.shade700, theme),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildWeeklyBackendSummaryCard(ThemeData theme, Map<String, dynamic> report) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Weekly Server Summary', style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
              Text(
                report['period']?.toString() ?? 'Last 7 Days',
                style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.primary, fontWeight: FontWeight.w600),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              _buildSummaryPill('Cigarettes (7d): ${report['cigarettesLogged7Days'] ?? 0}', Colors.orange, theme),
              _buildSummaryPill('Alcohol (7d): ${report['alcoholLogged7Days'] ?? 0}', Colors.purple, theme),
              _buildSummaryPill('Water (7d): ${report['waterLiters7Days'] ?? 0}L', Colors.blue, theme),
              _buildSummaryPill('Goal Days: ${report['waterGoalMetDays'] ?? 0}/7', Colors.teal, theme),
            ],
          ),
          if (report['scoreTrend'] != null) ...[
            const SizedBox(height: 10),
            Text(
              'Trend: ${report['scoreTrend']} • Gum inflammation outlook: ${report['gumBleedingReduction'] ?? '10% reduction'}',
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withValues(alpha: 0.7)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSummaryPill(String text, Color color, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color)),
    );
  }

  Widget _buildSimResult(String title, String value, Color color, ThemeData theme) {
    return Column(
      children: [
        Text(value, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold, color: color)),
        Text(title, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurface.withOpacity(0.6))),
      ],
    );
  }

  Widget _buildMilestonesGrid(ThemeData theme, HealthProvider hp) {
    final smokeDays = hp.smokeFreeDays;
    return Row(
      children: [
        Expanded(
          child: _buildMilestoneCard(
            '24 Hours',
            'CO Level Normal',
            smokeDays >= 1,
            Icons.shield,
            Colors.teal,
            theme,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMilestoneCard(
            '7 Days',
            'Taste Restored',
            smokeDays >= 7,
            Icons.star,
            Colors.amber.shade700,
            theme,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _buildMilestoneCard(
            '30 Days',
            'Gum Healing',
            smokeDays >= 30,
            Icons.emoji_events,
            Colors.purple,
            theme,
          ),
        ),
      ],
    );
  }

  Widget _buildMilestoneCard(String title, String sub, bool unlocked, IconData icon, Color color, ThemeData theme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: unlocked ? color.withOpacity(0.1) : theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: unlocked ? color : theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Icon(icon, color: unlocked ? color : theme.disabledColor, size: 28),
          const SizedBox(height: 8),
          Text(title, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(
            unlocked ? sub : 'Locked',
            style: theme.textTheme.bodySmall?.copyWith(color: unlocked ? color : theme.disabledColor, fontSize: 10),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class _RadialRingPainter extends CustomPainter {
  final double progress;
  final Color color;
  final Color backgroundColor;

  _RadialRingPainter({
    required this.progress,
    required this.color,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width - 16) / 2;

    final bgPaint = Paint()
      ..color = backgroundColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    final progressPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;

    canvas.drawCircle(center, radius, bgPaint);

    final sweepAngle = 2 * pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -pi / 2,
      sweepAngle,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RadialRingPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.color != color;
  }
}
