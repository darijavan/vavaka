import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

class FrostedSurface extends StatelessWidget {
  const FrostedSurface({
    super.key,
    required this.tint,
    this.tintOpacity = 0.60,
    this.borderRadius,
    required this.child,
  });

  final Color tint;
  final double tintOpacity;
  final BorderRadius? borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    final surface = BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 3, sigmaY: 3),
      enabled: !highContrast,
      child: Material(
        color: highContrast ? tint : tint.withValues(alpha: tintOpacity),
        borderRadius: borderRadius,
        child: child,
      ),
    );
    final radius = borderRadius;
    return radius == null
        ? ClipRect(child: surface)
        : ClipRRect(borderRadius: radius, child: surface);
  }
}
