import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/generator/wiring.dart';

void main() {
  for (final MapEntry(key: file, value: marker) in anchors.entries) {
    test('$file contains "$marker" exactly once', () {
      final hits = File(
        file,
      ).readAsLinesSync().where((line) => line.trim() == marker);
      expect(
        hits,
        hasLength(1),
        reason:
            'tool/generate.dart inserts code above this marker; restore it.',
      );
    });
  }
}
