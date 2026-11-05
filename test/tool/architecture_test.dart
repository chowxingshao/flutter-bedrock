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
}
