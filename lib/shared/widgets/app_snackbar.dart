import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';

class AppSnackbar {
  static String? _lastMessage;
  static DateTime? _lastShownAt;

  static void success(BuildContext context, String message) {
    _show(context, message, AppColors.success);
  }

  static void error(BuildContext context, String message) {
    _show(context, message, AppColors.error, clearQueue: true);
  }

  static void info(BuildContext context, String message) {
    _show(context, message, AppColors.info);
  }

  static void clear(BuildContext context) {
    ScaffoldMessenger.of(context).clearSnackBars();
  }

  static void _show(
    BuildContext context,
    String message,
    Color color, {
    bool clearQueue = false,
  }) {
    final now = DateTime.now();
    if (_lastMessage == message &&
        _lastShownAt != null &&
        now.difference(_lastShownAt!) < const Duration(milliseconds: 1500)) {
      return;
    }
    _lastMessage = message;
    _lastShownAt = now;

    final messenger = ScaffoldMessenger.of(context);
    if (clearQueue) {
      messenger.clearSnackBars();
    } else {
      messenger.hideCurrentSnackBar();
    }

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        margin: const EdgeInsets.all(16),
      ),
    );
  }
}