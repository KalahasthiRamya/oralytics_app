import 'package:flutter/material.dart';
import 'dart:math' as math;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

enum ToothStatus { healthy, pain, bleeding, missing }

class InteractiveToothMap extends StatefulWidget {
  final Function(int, ToothStatus)? onToothStatusChanged;
  final Function(Map<int, ToothStatus>)? onMapChanged;
  final Map<int, ToothStatus>? initialStatuses;
  final String? userId;

  const InteractiveToothMap({
    super.key,
    this.onToothStatusChanged,
    this.onMapChanged,
    this.initialStatuses,
    this.userId,
  });

  @override
  State<InteractiveToothMap> createState() => _InteractiveToothMapState();
}

class _InteractiveToothMapState extends State<InteractiveToothMap> {
  final Map<int, ToothStatus> _toothStatuses = {};

  String get _storageKey {
    final uid = widget.userId?.trim();
    if (uid != null && uid.isNotEmpty) {
      return 'oralytics_tooth_statuses_$uid';
    }
    return 'tooth_statuses_guest';
  }

  @override
  void initState() {
    super.initState();
    if (widget.initialStatuses != null) {
      _toothStatuses.addAll(widget.initialStatuses!);
    } else {
      _loadSavedToothStatuses();
    }
  }

  @override
  void didUpdateWidget(covariant InteractiveToothMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialStatuses != null && widget.initialStatuses != oldWidget.initialStatuses) {
      setState(() {
        _toothStatuses
          ..clear()
          ..addAll(widget.initialStatuses!);
      });
    } else if (widget.userId != oldWidget.userId && widget.initialStatuses == null) {
      _toothStatuses.clear();
      _loadSavedToothStatuses();
    }
  }

  Future<void> _loadSavedToothStatuses() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final String? jsonStr = prefs.getString(_storageKey);
      if (jsonStr != null) {
        final Map<String, dynamic> decoded = json.decode(jsonStr);
        if (!mounted) return;
        setState(() {
          decoded.forEach((key, value) {
            final int? index = int.tryParse(key);
            if (index != null) {
              if (value is int && value >= 0 && value < ToothStatus.values.length) {
                _toothStatuses[index] = ToothStatus.values[value];
              } else if (value is String) {
                final match = ToothStatus.values.where((s) => s.name == value);
                if (match.isNotEmpty) {
                  _toothStatuses[index] = match.first;
                }
              }
            }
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
      await prefs.setString(_storageKey, json.encode(toSave));
    } catch (e) {
      debugPrint("Error saving tooth statuses: $e");
    }
  }

  void _toggleToothStatus(int index) {
    setState(() {
      final current = _toothStatuses[index] ?? ToothStatus.healthy;
      ToothStatus next;
      switch (current) {
        case ToothStatus.healthy:
          next = ToothStatus.pain;
          break;
        case ToothStatus.pain:
          next = ToothStatus.bleeding;
          break;
        case ToothStatus.bleeding:
          next = ToothStatus.missing;
          break;
        case ToothStatus.missing:
          next = ToothStatus.healthy;
          break;
      }
      if (next == ToothStatus.healthy) {
        _toothStatuses.remove(index);
      } else {
        _toothStatuses[index] = next;
      }
    });
    _saveToothStatuses();
    final updatedStatus = _toothStatuses[index] ?? ToothStatus.healthy;
    widget.onToothStatusChanged?.call(index, updatedStatus);
    widget.onMapChanged?.call(Map<int, ToothStatus>.from(_toothStatuses));
  }

  Color _getColorForStatus(ToothStatus status, ThemeData theme) {
    switch (status) {
      case ToothStatus.healthy:
        return theme.colorScheme.surface;
      case ToothStatus.pain:
        return Colors.orange;
      case ToothStatus.bleeding:
        return theme.colorScheme.error;
      case ToothStatus.missing:
        return theme.colorScheme.onSurface.withValues(alpha: 0.1);
    }
  }

  Widget _buildArch(bool isUpper, double radius, ThemeData theme) {
    return SizedBox(
      width: radius * 2,
      height: radius * 1.15,
      child: Stack(
        alignment: Alignment.center,
        children: List.generate(16, (i) {
          final int toothIndex = isUpper ? i : i + 16;
          final double normalizedIndex = i / 15.0;

          final double uAngle = isUpper
              ? (math.pi * 1.1) - (normalizedIndex * math.pi * 1.2)
              : (math.pi * -0.1) + (normalizedIndex * math.pi * 1.2);

          final double x = radius + (radius * 0.78 * math.cos(uAngle));
          final double y = isUpper
              ? (radius * 0.72) + (radius * 0.68 * math.sin(uAngle))
              : (radius * 0.42) - (radius * 0.68 * math.sin(uAngle));

          final status = _toothStatuses[toothIndex] ?? ToothStatus.healthy;

          return Positioned(
            left: (x - 13).clamp(0.0, (radius * 2) - 26),
            top: (y - 15).clamp(0.0, (radius * 1.15) - 30),
            child: GestureDetector(
              onTap: () => _toggleToothStatus(toothIndex),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 26,
                height: 30,
                decoration: BoxDecoration(
                  color: _getColorForStatus(status, theme),
                  shape: BoxShape.rectangle,
                  borderRadius: isUpper
                      ? const BorderRadius.vertical(top: Radius.circular(8), bottom: Radius.circular(14))
                      : const BorderRadius.vertical(top: Radius.circular(14), bottom: Radius.circular(8)),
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
                      fontSize: 9,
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

    return LayoutBuilder(
      builder: (context, constraints) {
        final double availableWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width - 48;
        final double radius = math.max(100.0, math.min((availableWidth - 16) / 2, 155.0));

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Upper Arch (Maxillary)', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _buildArch(true, radius, theme),
            const SizedBox(height: 12),
            Text('Lower Arch (Mandibular)', style: theme.textTheme.titleMedium),
            const SizedBox(height: 12),
            _buildArch(false, radius, theme),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: theme.colorScheme.onSurface.withValues(alpha: 0.1)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('Tap teeth to cycle status', style: theme.textTheme.bodyMedium?.copyWith(fontStyle: FontStyle.italic)),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 20,
                    runSpacing: 12,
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
      },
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
