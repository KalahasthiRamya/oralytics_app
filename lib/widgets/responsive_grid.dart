import 'package:flutter/material.dart';
import 'responsive_layout.dart';

class ResponsiveGrid extends StatelessWidget {
  final List<Widget> children;
  final double spacing;
  final double runSpacing;
  final int mobileCrossAxisCount;
  final int tabletCrossAxisCount;
  final int desktopCrossAxisCount;
  final double childAspectRatio;

  const ResponsiveGrid({
    super.key,
    required this.children,
    this.spacing = 16.0,
    this.runSpacing = 16.0,
    this.mobileCrossAxisCount = 1,
    this.tabletCrossAxisCount = 2,
    this.desktopCrossAxisCount = 4,
    this.childAspectRatio = 1.3,
  });

  @override
  Widget build(BuildContext context) {
    int crossAxisCount = mobileCrossAxisCount;
    if (ResponsiveLayout.isDesktop(context)) {
      crossAxisCount = desktopCrossAxisCount;
    } else if (ResponsiveLayout.isTablet(context)) {
      crossAxisCount = tabletCrossAxisCount;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final itemWidth = (constraints.maxWidth - (spacing * (crossAxisCount - 1))) / crossAxisCount;

        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: children.map((child) {
            return SizedBox(
              width: itemWidth,
              child: child,
            );
          }).toList(),
        );
      },
    );
  }
}
