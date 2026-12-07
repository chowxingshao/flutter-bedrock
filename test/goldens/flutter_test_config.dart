import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Share of pixels allowed to differ (0.5 %). Goldens are compared on Linux
/// only; this absorbs anti-aliasing and Flutter-version differences between
/// local Linux and CI.
/// Do not raise it to make a failure pass. Regenerate instead
/// (docs/testing.md).
const goldenTolerance = 0.005;

/// Applies to tests in test/goldens/ only (flutter_test picks the nearest
/// flutter_test_config.dart).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final current = goldenFileComparator;
  if (current is LocalFileComparator) {
    goldenFileComparator = TolerantGoldenComparator(
      current.basedir.resolve('golden_test.dart'),
    );
  }
  await testMain();
}

/// A [LocalFileComparator] that passes when at most [goldenTolerance] of the
/// pixels differ. Beyond that it fails and writes the usual failure images to
/// a `failures/` folder next to the golden test file.
class TolerantGoldenComparator extends LocalFileComparator {
  TolerantGoldenComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (result.passed || result.diffPercent <= goldenTolerance) {
      result.dispose();
      return true;
    }
    final error = await generateFailureOutput(result, golden, basedir);
    result.dispose();
    throw FlutterError(error);
  }
}
