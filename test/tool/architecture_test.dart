import 'package:flutter_test/flutter_test.dart';
import '../../tool/check_architecture.dart';

void main() {
  test('SDK imports are allowed and feature dependencies are rejected', () {
    expect(
      architectureViolations('lib/core/storage.dart', "import 'dart:io';"),
      isEmpty,
    );
    expect(
      architectureViolations(
        'lib/core/storage.dart',
        "import 'package:flutter_bedrock/features/items/domain/item.dart';",
      ),
      hasLength(1),
    );
    expect(
      architectureViolations(
        'lib/features/notes/data/source.dart',
        "import 'package:flutter_bedrock/features/items/domain/item.dart';",
      ),
      hasLength(1),
    );
  });

  test('only app composition imports lib/debug', () {
    const debug = "import 'package:flutter_bedrock/debug/debug_tools.dart';";
    for (final file in [
      'lib/core/config/env.dart',
      'lib/shared/widgets/app_card/app_card.dart',
      'lib/features/items/presentation/screens/items_screen.dart',
      'lib/app/screens/settings_screen.dart',
      'lib/demo/mock_backend.dart',
    ]) {
      expect(
        architectureViolations(file, debug),
        [contains('lib/debug is dev/staging only')],
        reason: file,
      );
    }
    for (final file in [
      'lib/app/app.dart',
      'lib/bootstrap.dart',
      'lib/app/composition/debug_composition.dart',
      'lib/debug/panels/actions_panel.dart',
    ]) {
      expect(architectureViolations(file, debug), isEmpty, reason: file);
    }
    expect(
      architectureViolations(
        'lib/features/items/data/source.dart',
        "import '../../../debug/debug_tools.dart';",
      ),
      hasLength(1),
    );
  });
}
