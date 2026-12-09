import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_debug_exclusion.dart';

Uint8List _bytes(List<int> middle) =>
    Uint8List.fromList([...List.filled(1000, 7), ...middle, 0, 1, 2]);

void main() {
  const marker = 'bedrock-debug-drawer-test';

  test('finds the marker as Latin-1 and as UTF-16LE', () {
    expect(containsMarker(_bytes(latin1.encode(marker)), marker), isTrue);
    final utf16 = [
      for (final unit in marker.codeUnits) ...[unit & 0xff, unit >> 8],
    ];
    expect(containsMarker(_bytes(utf16), marker), isTrue);
  });

  test('a partial or absent marker is not found', () {
    expect(
      containsMarker(_bytes(latin1.encode('bedrock-debug')), marker),
      isFalse,
    );
    expect(containsMarker(_bytes(const []), marker), isFalse);
  });

  test('reads the marker from debug_tools.dart source', () {
    expect(
      readMarker("const String debugToolsMarker = 'abc-123';"),
      'abc-123',
    );
    expect(() => readMarker('nothing here'), throwsFormatException);
  });

  test('the real marker source parses', () {
    final source = File('lib/debug/debug_tools.dart').readAsStringSync();
    expect(readMarker(source), isNotEmpty);
  });

  group('runCheck', () {
    late Directory dir;
    late String markerSource;
    setUp(() {
      dir = Directory.systemTemp.createTempSync('exclusion');
      markerSource = '${dir.path}/debug_tools.dart';
      File(
        markerSource,
      ).writeAsStringSync("const String debugToolsMarker = '$marker';");
    });
    tearDown(() => dir.deleteSync(recursive: true));

    Future<int> check(List<int> content, String expect) {
      final file = File('${dir.path}/bin')..writeAsBytesSync(_bytes(content));
      return runCheck(
        [file.path, '--expect', expect],
        out: StringBuffer(),
        err: StringBuffer(),
        markerSourcePath: markerSource,
      );
    }

    test('absent holds only without the marker', () async {
      expect(await check(const [], 'absent'), 0);
      expect(await check(latin1.encode(marker), 'absent'), 1);
    });

    test('present holds only with the marker', () async {
      expect(await check(latin1.encode(marker), 'present'), 0);
      expect(await check(const [], 'present'), 1);
    });

    test('usage errors exit 64', () async {
      final err = StringBuffer();
      expect(await runCheck(const [], err: err, out: StringBuffer()), 64);
      expect(
        await runCheck(
          ['${dir.path}/missing', '--expect', 'absent'],
          err: err,
          out: StringBuffer(),
          markerSourcePath: markerSource,
        ),
        64,
      );
      expect(
        await runCheck(
          [markerSource, '--expect', 'maybe'],
          err: err,
          out: StringBuffer(),
          markerSourcePath: markerSource,
        ),
        64,
      );
    });
  });
}
