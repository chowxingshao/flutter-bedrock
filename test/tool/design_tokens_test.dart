import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_design_tokens.dart';

void main() {
  final spacing = parseTokenScale(
    File('lib/shared/theme/resources/app_spacing.dart').readAsStringSync(),
  );
  final radius = parseTokenScale(
    File('lib/shared/theme/resources/app_radius.dart').readAsStringSync(),
  );
  List<String> scan(String source) => tokenViolations(
    'lib/features/demo/demo.dart',
    source,
    spacing: spacing,
    radius: radius,
  );

  test('parses the token scales from the theme files', () {
    expect(spacing, {
      4.0: 'xs',
      8.0: 'sm',
      16.0: 'md',
      24.0: 'lg',
      32.0: 'xl',
      48.0: 'xxl',
    });
    expect(radius[12.0], 'md');
  });

  group('flags', () {
    test('a numeric SizedBox gap and names the token', () {
      expect(scan('const SizedBox(height: 16);'), [
        'lib/features/demo/demo.dart:1: SizedBox uses 16; use AppSpacing.md',
      ]);
    });

    test('an off-scale value inside a multi-line EdgeInsets call', () {
      final violations = scan(
        'const EdgeInsets.symmetric(\n'
        '  horizontal: AppSpacing.md,\n'
        '  vertical: 12,\n'
        ');',
      );
      expect(violations, hasLength(1));
      expect(
        violations.single,
        startsWith(
          'lib/features/demo/demo.dart:3: EdgeInsets.symmetric uses 12, '
          'which is not on the AppSpacing scale (xs 4, sm 8, md 16',
        ),
      );
      expect(violations.single, endsWith('// token-ok: <reason>'));
    });

    test('directional insets', () {
      expect(
        scan('EdgeInsetsDirectional.only(start: 8)').single,
        endsWith('use AppSpacing.sm'),
      );
    });

    test('radius literals', () {
      expect(
        scan('BorderRadius.circular(12)').single,
        endsWith('use AppRadius.md'),
      );
      expect(
        scan('Radius.circular(3)').single,
        contains('not on the AppRadius scale'),
      );
    });

    test('raw colours', () {
      expect(scan('const Color(0xFF112233)'), hasLength(1));
      expect(scan('Color.fromARGB(255, 0, 0, 0)'), hasLength(1));
      expect(
        scan('Colors.black.withValues(alpha: 0.5)').single,
        contains('Colors.black is a raw colour'),
      );
    });

    test('a token-ok marker without a reason', () {
      expect(
        scan('const SizedBox(height: 12), // token-ok'),
        contains(contains('token-ok needs a reason')),
      );
    });
  });

  group('allows', () {
    for (final source in [
      'const SizedBox(height: AppSpacing.md)',
      'SizedBox(width: double.infinity)',
      'const SizedBox(child: Text("x", style: TextStyle(fontSize: 14)))',
      'EdgeInsets.all(0)',
      'EdgeInsets.zero',
      'BorderRadius.circular(AppRadius.lg * t)',
      'context.appColors.primary',
      'AppColors.light.primary',
      'Colors.transparent',
      '// SizedBox(height: 16)',
      "final s = 'SizedBox(height: 16) Colors.black';",
      'final s = r"EdgeInsets.all(8)";',
      "final s = '''\nColors.black\n''';",
      '/* Color(0xFF000000) */',
      'const SizedBox(height: 12), // token-ok: matches the brand spec',
      '// token-ok: matches the brand spec\nconst SizedBox(height: 12),',
    ]) {
      test(source, () => expect(scan(source), isEmpty));
    }
  });

  test('scope skips theme, generated and l10n output', () {
    expect(isInTokenScope('lib/features/items/x.dart'), isTrue);
    expect(isInTokenScope('lib/shared/widgets/x.dart'), isTrue);
    expect(
      isInTokenScope('lib/shared/theme/resources/app_colors.dart'),
      isFalse,
    );
    expect(
      isInTokenScope('lib/l10n/generated/app_localizations.dart'),
      isFalse,
    );
    expect(isInTokenScope('lib/core/storage/app_database.g.dart'), isFalse);
    expect(isInTokenScope('test/x.dart'), isFalse);
  });

  test('blanking keeps offsets and line breaks', () {
    const source = "a('b') // c\nd";
    final blanked = blankCommentsAndStrings(source);
    expect(blanked.length, source.length);
    expect(blanked, 'a(   )     \nd');
  });

  test('lib/ has no design-token violations', () {
    final violations = scanTree(Directory.current);
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
