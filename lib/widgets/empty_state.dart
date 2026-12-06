import 'package:flutter/material.dart';

import '../theme.dart';

/// Centred icon bubble with a short message, used by empty tabs.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    this.iconColor,
    this.message,
    this.action,
  });

  final IconData icon;
  final Color? iconColor;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = VavakaColors.of(context);
    final insets = MediaQuery.paddingOf(context);
    return Padding(
      padding: EdgeInsets.only(top: insets.top, bottom: insets.bottom),
      child: Center(
        child: SingleChildScrollView(
          primary: false,
          padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: colors.surfaceRaised,
                child: Icon(icon, size: 28, color: iconColor ?? colors.accent),
              ),
              if (message != null) ...[
                const SizedBox(height: 24),
                Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: VavakaText.footnote.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
              if (action != null) ...[const SizedBox(height: 24), action!],
            ],
          ),
        ),
      ),
    );
  }
}
