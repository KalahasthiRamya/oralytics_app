import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

enum ToothStatus { healthy, pain, bleeding, missing }

class InteractiveToothMap extends StatefulWidget {
  final Function(int, ToothStatus)? onToothStatusChanged;

  const InteractiveToothMap({super.key, this.onToothStatusChanged});

  @override
  State<InteractiveToothMap> createState() => _InteractiveToothMapState();
}

class _InteractiveToothMapState extends State<InteractiveToothMap> {
  final Map<int, ToothStatus> _toothStatuses = {};

  @override
  void initState() {
    super.initState();
    _loadSavedToothStatuses();
  }

  Future<void> _loadSavedToothStatuses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonStr = prefs.getString('tooth_statuses');
      if (jsonStr != null) {
        final Map<String, dynamic> decoded = json.decode(jsonStr);
        setState(() {
          decoded.forEach((key, value) {
            final int index = int.parse(key);
            final ToothStatus status = ToothStatus.values[value as int];
            _toothStatuses[index] = status;
          });
        });
      }
    } catch (e) {
      debugPrint("Error loading tooth statuses: $e");
    }
  }

  Future<void> _saveToothStatuses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final Map<String, int> toSave = {};
      _toothStatuses.forEach((key, value) {
        toSave[key.toString()] = value.index;
      });
      await prefs.setString('tooth_statuses', json.encode(toSave));
    } catch (e) {
      debugPrint("Error saving tooth statuses: $e");
    }
  }

  void _toggleToothStatus(int index) {
    setState(() {
      final current = _toothStatuses[index] ?? ToothStatus.healthy;
      ToothStatus next;
      switch (current) {
        case ToothStatus.healthy: next = ToothStatus.pain; break;
        case ToothStatus.pain: next = ToothStatus.bleeding; break;
        case ToothStatus.bleeding: next = ToothStatus.missing; break;
        case ToothStatus.missing: next = ToothStatus.healthy; break;
      }
      _toothStatuses[index] = next;
    });
    _saveToothStatuses();
    if (widget.onToothStatusChanged != null) {
      widget.onToothStatusChanged!(index, _toothStatuses[index]!);
    }
  }

  Color _getColorForStatus(ToothStatus status, ThemeData theme) {
    switch (status) {
      case ToothStatus.healthy: return theme.colorScheme.surface;
      case ToothStatus.pain: return Colors.orange;
      case ToothStatus.bleeding: return theme.colorScheme.error;
      case ToothStatus.missing: return theme.colorScheme.onSurface.withValues(alpha: 0.1);
    }
  }

  Widget _buildArch(bool isUpper, double radius, ThemeData theme) {
    return SizedBox(
      width: radius * 2,
      height: radius * 1.5,
      child: Stack(
        alignment: Alignment.center,
        children: List.generate(16, (i) {
          final int toothIndex = isUpper ? i : i + 16;
          final double normalizedIndex = i / 15.0; // 0.0 to 1.0
          
          // Dental arch mathematical layout (U-Shape / Parabola)
          final double uAngle = isUpper 
              ? (math.pi * 1.1) - (normalizedIndex * math.pi * 1.2) 
              : (math.pi * -0.1) + (normalizedIndex * math.pi * 1.2); 
              
          final double x = radius + (radius * 0.8 * math.cos(uAngle));
          final double y = isUpper 
              ? radius + (radius * 0.8 * math.sin(uAngle)) - (radius * 0.4)
              : radius - (radius * 0.8 * math.sin(uAngle)) - (radius * 0.4);

          final status = _toothStatuses[toothIndex] ?? ToothStatus.healthy;

          return Positioned(
            left: x - 15,
            top: y - 15,
            child: GestureDetector(
              onTap: () => _toggleToothStatus(toothIndex),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 30,
                height: 35,
                decoration: BoxDecoration(
                  color: _getColorForStatus(status, theme),
                  shape: BoxShape.rectangle,
                  borderRadius: isUpper 
                    ? const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(16))
                    : const BorderRadius.vertical(top: Radius.circular(16), bottom: Radius.circular(8)),
                  border: Border.all(
                    color: status == ToothStatus.healthy 
                        ? theme.colorScheme.onSurface.withValues(alpha: 0.3)
                        : Colors.transparent,
                    width: 2,
                  ),
                  boxShadow: (status == ToothStatus.pain || status == ToothStatus.bleeding)
                      ? [BoxShadow(color: _getColorForStatus(status, theme).withValues(alpha: 0.5), blurRadius: 8, spreadRadius: 2)]
                      : [],
                ),
                child: Center(
                  child: Text(
                    '${toothIndex + 1}',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: status == ToothStatus.healthy || status == ToothStatus.missing
                          ? theme.colorScheme.onSurface 
                          : Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screenWidth = MediaQuery.of(context).size.width;
    final radius = (screenWidth - 48) / 2;

    return Column(
      children: [
        Text('Upper Arch (Maxillary)', style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        _buildArch(true, radius, theme),
        const SizedBox(height: 16),
        Text('Lower Arch (Mandibular)', style: theme.textTheme.titleMedium),
        const SizedBox(height: 16),
        _buildArch(false, radius, theme),
        const SizedBox(height: 32),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
          ),
          child: Column(
            children: [
              Text('Tap teeth to cycle status', style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 24,
                runSpacing: 16,
                alignment: WrapAlignment.center,
                children: [
                  _buildLegendItem(theme, ToothStatus.healthy, 'Healthy'),
                  _buildLegendItem(theme, ToothStatus.pain, 'Pain (Sensitivity)'),
                  _buildLegendItem(theme, ToothStatus.bleeding, 'Bleeding'),
                  _buildLegendItem(theme, ToothStatus.missing, 'Missing/Extracted'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildLegendItem(ThemeData theme, ToothStatus status, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: _getColorForStatus(status, theme),
            borderRadius: BorderRadius.circular(4),
            border: Border.all(
              color: status == ToothStatus.healthy ? theme.colorScheme.onSurface.withValues(alpha: 0.3) : Colors.transparent,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(label, style: theme.textTheme.bodySmall),
      ],
    );
  }
}
