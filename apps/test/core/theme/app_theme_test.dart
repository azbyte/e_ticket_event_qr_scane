import 'package:e_ticket_event_qr_scane/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('text theme separates display, heading, and body hierarchy', () {
    final theme = AppTheme.lightTheme.textTheme;

    expect(
      theme.displayLarge!.fontSize,
      greaterThan(theme.headlineLarge!.fontSize!),
    );
    expect(
      theme.headlineLarge!.fontSize,
      greaterThan(theme.titleLarge!.fontSize!),
    );
    expect(
      theme.titleLarge!.fontSize,
      greaterThan(theme.bodyMedium!.fontSize!),
    );
    expect(theme.bodyMedium!.fontSize, AppTheme.fontSizeBody);
  });

  test('text weights reserve bold for display and metric styles', () {
    final theme = AppTheme.lightTheme.textTheme;

    expect(theme.displayLarge!.fontWeight, FontWeight.w700);
    expect(theme.displaySmall!.fontWeight, FontWeight.w700);
    expect(theme.headlineLarge!.fontWeight, FontWeight.w600);
    expect(theme.headlineMedium!.fontWeight, FontWeight.w600);
    expect(theme.titleLarge!.fontWeight, FontWeight.w600);
    expect(theme.bodyMedium!.fontWeight, FontWeight.w400);
    expect(theme.labelMedium!.fontWeight, FontWeight.w500);
    expect(
      AppTheme.lightTheme.appBarTheme.titleTextStyle!.fontWeight,
      FontWeight.w600,
    );
  });

  test('button text uses the shared medium-weight action style', () {
    final style = AppTheme.lightTheme.filledButtonTheme.style!;
    final textStyle = style.textStyle!.resolve(const <WidgetState>{})!;

    expect(textStyle.fontSize, AppTheme.fontSizeButton);
    expect(textStyle.fontWeight, FontWeight.w600);
  });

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
