import 'package:flutter/material.dart';

enum FeedbackKind { success, error, warning, information }

abstract final class RenovaFeedback {
  static void show(
    BuildContext context, {
    required String message,
    required FeedbackKind kind,
  }) {
    final colors = Theme.of(context).colorScheme;
    final (color, icon) = switch (kind) {
      FeedbackKind.success => (
        const Color(0xFF16866A),
        Icons.check_circle_outline,
      ),
      FeedbackKind.error => (colors.error, Icons.error_outline),
      FeedbackKind.warning => (
        const Color(0xFFAD7314),
        Icons.warning_amber_rounded,
      ),
      FeedbackKind.information => (colors.primary, Icons.info_outline),
    };
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: color,
          duration: const Duration(seconds: 4),
          content: Row(
            children: [
              Icon(icon, color: Colors.white),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
  }
}
