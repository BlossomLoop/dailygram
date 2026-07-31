import 'package:dailygram/app/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppTheme', () {
    test('provides a Material 3 light theme', () {
      final theme = AppTheme.light();

      expect(theme.useMaterial3, isTrue);
      expect(theme.brightness, Brightness.light);
      expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
    });

    test(
      'provides a Material 3 dark theme without a pure black background',
      () {
        final theme = AppTheme.dark();

        expect(theme.useMaterial3, isTrue);
        expect(theme.brightness, Brightness.dark);
        expect(theme.scaffoldBackgroundColor, isNot(Colors.black));
        expect(theme.scaffoldBackgroundColor, theme.colorScheme.surface);
        expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);

        final surfaceLuminance = theme.colorScheme.surface.computeLuminance();
        expect(surfaceLuminance, greaterThan(0));
        expect(surfaceLuminance, lessThan(0.2));
        expect(
          _contrastRatio(
            theme.colorScheme.surface,
            theme.colorScheme.onSurface,
          ),
          greaterThanOrEqualTo(4.5),
        );
      },
    );
  });
}

double _contrastRatio(Color first, Color second) {
  final firstLuminance = first.computeLuminance();
  final secondLuminance = second.computeLuminance();
  final lighter = firstLuminance > secondLuminance
      ? firstLuminance
      : secondLuminance;
  final darker = firstLuminance < secondLuminance
      ? firstLuminance
      : secondLuminance;

  return (lighter + 0.05) / (darker + 0.05);
}
