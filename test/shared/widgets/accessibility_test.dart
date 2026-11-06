import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  testWidgets(
    'representative shared controls keep labels contrast and tap targets',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(
        tester,
        Scaffold(
          body: Column(
            children: [
              AppButton(label: 'Save', onPressed: () {}),
              AppSwitch(label: 'Notifications', value: true, onChanged: (_) {}),
              const AppTextField(label: 'Name'),
            ],
          ),
        ),
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      semantics.dispose();
    },
  );
}
