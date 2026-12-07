@Tags(['golden'])
library;

import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_card/app_card.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_empty_state.dart';
import 'package:flutter_test/flutter_test.dart';

import 'golden_harness.dart';

void main() {
  group('shared widget goldens', () {
    for (final brightness in Brightness.values) {
      final mode = brightness.name;

      Future<void> expectGolden(String name) => expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/${name}_$mode.png'),
      );

      testWidgets('AppButton variants ($mode)', (tester) async {
        await pumpGolden(
          tester,
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final variant in AppButtonVariant.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: AppButton(
                    label: variant.name,
                    variant: variant,
                    onPressed: () {},
                  ),
                ),
            ],
          ),
          brightness: brightness,
          size: const Size(360, 300),
        );
        await expectGolden('app_button');
      });

      testWidgets('AppCard ($mode)', (tester) async {
        await pumpGolden(
          tester,
          const AppCard(child: Text('Card content')),
          brightness: brightness,
          size: const Size(360, 160),
        );
        await expectGolden('app_card');
      });

      testWidgets('AppListTile ($mode)', (tester) async {
        await pumpGolden(
          tester,
          const AppListTile(
            title: 'Title',
            subtitle: 'Subtitle',
            leading: AppIcon(AppIcons.home),
          ),
          brightness: brightness,
          size: const Size(360, 140),
        );
        await expectGolden('app_list_tile');
      });

      testWidgets('AppTextField with an error ($mode)', (tester) async {
        await pumpGolden(
          tester,
          const AppTextField(
            label: 'Email',
            hint: 'name@example.test',
            errorText: 'Enter a valid email',
          ),
          brightness: brightness,
          size: const Size(360, 200),
        );
        await expectGolden('app_text_field_error');
      });

      testWidgets('AppEmptyState ($mode)', (tester) async {
        await pumpGolden(
          tester,
          const AppEmptyState(
            title: 'Nothing here yet',
            message: 'Items you add appear here.',
            icon: AppIcons.search,
          ),
          brightness: brightness,
          size: const Size(360, 320),
        );
        await expectGolden('app_empty_state');
      });
    }
  }, skip: goldenSkipReason);
}
