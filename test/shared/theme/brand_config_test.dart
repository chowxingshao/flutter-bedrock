import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/brand_config.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('default convenience theme uses the same neutral brand as the app', () {
    expect(
      AppTheme.of().colorScheme.primary,
      AppTheme.forBrightness(Brightness.light).colorScheme.primary,
    );
  });

  testWidgets('shared wrappers inherit brand geometry', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.forBrightness(
          Brightness.light,
          brand: const BrandConfig(radius: 24, borderWidth: 3),
        ),
        home: Scaffold(
          body: Column(
            children: [
              AppButton(label: 'Action', onPressed: () {}),
              const AppCard(
                child: Text('Card'),
              ),
            ],
          ),
        ),
      ),
    );
    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    final shape = button.style!.shape!.resolve({})! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(24));
    final card = tester.widget<Card>(find.byType(Card));
    expect(
      (card.shape! as RoundedRectangleBorder).borderRadius,
      BorderRadius.circular(24),
    );
    expect((card.shape! as RoundedRectangleBorder).side.width, 3);
  });

  test('brand radius and borders reach Material controls', () {
    final theme = AppTheme.forBrightness(
      Brightness.light,
      brand: const BrandConfig(radius: 24, borderWidth: 3),
    );
    final shape = theme.cardTheme.shape! as RoundedRectangleBorder;
    expect(shape.borderRadius, BorderRadius.circular(24));
    final border =
        theme.inputDecorationTheme.enabledBorder! as OutlineInputBorder;
    expect(border.borderSide.width, 3);
    expect(theme.textTheme.bodyMedium!.fontFamily, isNot('Montserrat'));
  });
  test(
    'brand builds both appearances and preserves accessible tap targets',
    () {
      final light = AppTheme.forBrightness(Brightness.light);
      final dark = AppTheme.forBrightness(Brightness.dark);
      expect(light.brightness, Brightness.light);
      expect(dark.brightness, Brightness.dark);
      expect(light.colorScheme.primary, isNot(dark.colorScheme.primary));
      expect(light.materialTapTargetSize, MaterialTapTargetSize.padded);
    },
  );
}
