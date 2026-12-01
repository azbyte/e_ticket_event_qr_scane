import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('snackbars use a light floating surface with readable text', () {
    final theme = AppTheme.lightTheme.snackBarTheme;

    expect(theme.backgroundColor, AppTheme.warmLightGray);
    expect(theme.contentTextStyle?.color, AppTheme.offBlack);
    expect(theme.behavior, SnackBarBehavior.floating);
    expect(
      theme.insetPadding,
      const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
    );
  });
}
