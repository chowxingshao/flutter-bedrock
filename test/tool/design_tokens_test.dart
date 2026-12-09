import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/check_design_tokens.dart';

void main() {
  // A synthetic scale, so rebranding AppSpacing/AppRadius cannot break these.
  final spacing = <double, String>{
    4: 'xs',
    8: 'sm',
    16: 'md',
    24: 'lg',
    32: 'xl',
    48: 'xxl',
  };
  final radius = <double, String>{
    4: 'sm',
    12: 'md',
    16: 'lg',
    32: 'xl',
    999: 'pill',
  };
  final iconSizes = <double, String>{
    14: 'xs',
    18: 'sm',
    24: 'md',
    32: 'lg',
    48: 'xl',
    64: 'xxl',
  };
  final durations = <int, String>{
    100: 'micro',
    150: 'fast',
    250: 'normal',
    400: 'moderate',
    600: 'slow',
  };
  List<String> scan(String source) => tokenViolations(
    'lib/features/demo/demo.dart',
    source,
    spacing: spacing,
    radius: radius,
    iconSizes: iconSizes,
    durations: durations,
  );

  test('parses a token scale from source', () {
    const source = '''
class AppSpacing {
  static const double xs = 4;
  static const double md = 16;
}
''';
    expect(parseTokenScale(source), {4.0: 'xs', 16.0: 'md'});
  });

  test('parses a duration scale from source', () {
    const source = '''
abstract final class AppDuration {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration slow = Duration(milliseconds: 600);
}
''';
    expect(parseDurationScale(source), {150: 'fast', 600: 'slow'});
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

    test('other size and radius constructors', () {
      expect(scan('SizedBox.square(dimension: 20)'), hasLength(1));
      expect(scan('SizedBox.fromSize(size: Size(40, 40))'), isNotEmpty);
      expect(
        scan('Radius.elliptical(4, 8)').join(),
        contains('AppRadius'),
      );
      expect(
        scan('BorderRadiusDirectional.circular(12)').single,
        endsWith('use AppRadius.md'),
      );
    });

    test('Color.fromRGBO and interpolated colours', () {
      expect(scan('Color.fromRGBO(0, 0, 0, 1)'), hasLength(1));
      expect(scan(r"final s = '${Colors.black}';"), hasLength(1));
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

    test('a numeric fontSize', () {
      expect(
        scan('TextStyle(fontSize: 14)').single,
        'lib/features/demo/demo.dart:1: fontSize uses 14; use an '
        'AppTextStyles / Theme.of(context).textTheme style',
      );
    });

    test('a numeric icon size and names the token', () {
      expect(
        scan('AppIcon(AppIcons.home, size: 24)').single,
        'lib/features/demo/demo.dart:1: AppIcon size uses 24; '
        'use AppIconSize.md',
      );
      expect(
        scan('AppIcon(\n  AppIcons.home,\n  size: 20,\n)').single,
        startsWith(
          'lib/features/demo/demo.dart:3: AppIcon size uses 20, which is '
          'not on the AppIconSize scale (xs 14, sm 18, md 24',
        ),
      );
      expect(
        scan('IconButton(iconSize: 20, onPressed: null, icon: x)').single,
        contains('iconSize uses 20, which is not on the AppIconSize scale'),
      );
    });

    test('an animation Duration literal', () {
      expect(
        scan(
          'AnimatedOpacity(duration: const Duration(milliseconds: 250), '
          'opacity: 1)',
        ).single,
        'lib/features/demo/demo.dart:1: duration uses a Duration literal; '
        'use AppDuration.normal',
      );
      expect(
        scan(
          'AnimatedSwitcher(\n  reverseDuration: Duration(milliseconds: 90),\n)',
        ).single,
        startsWith(
          'lib/features/demo/demo.dart:2: reverseDuration uses a Duration '
          'literal that is not on the AppDuration scale (micro 100ms',
        ),
      );
      expect(
        scan('PageRouteBuilder(transitionDuration: Duration(seconds: 1))'),
        hasLength(1),
      );
    });

    test('a Curves reference outside the theme', () {
      expect(
        scan('final c = Curves.easeIn;').single,
        'lib/features/demo/demo.dart:1: Curves.easeIn is a raw curve; '
        'use an AppCurve token',
      );
    });

    test('a flutter_animate import outside lib/shared', () {
      expect(
        scan("import 'package:flutter_animate/flutter_animate.dart';\n").single,
        'lib/features/demo/demo.dart:1: flutter_animate is imported outside '
        'lib/shared; use the shared motion widgets (AppReveal, '
        'lib/shared/widgets/motion)',
      );
    });
  });

  group('flags position', () {
    test('a flutter_animate import reports its own line', () {
      expect(
        scan(
          "// header\nimport 'dart:io';\n"
          "import 'package:flutter_animate/flutter_animate.dart';\n",
        ).single,
        startsWith('lib/features/demo/demo.dart:3: flutter_animate'),
      );
    });
  });

  group('allows', () {
    for (final source in [
      'const SizedBox(height: AppSpacing.md)',
      'SizedBox(width: double.infinity)',
      'const SizedBox(child: Text("x", maxLines: 14))',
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
      'curve: AppCurve.enter,',
      '// Curves.easeIn in a comment',
      "final s = 'Curves.easeIn';",
    ]) {
      test(source, () => expect(scan(source), isEmpty));
    }
  });

  test('flutter_animate is allowed in lib/shared and bootstrap', () {
    const source = "import 'package:flutter_animate/flutter_animate.dart';\n";
    for (final file in [
      'lib/shared/widgets/app_reveal/app_reveal.dart',
      'lib/bootstrap.dart',
    ]) {
      expect(
        tokenViolations(
          file,
          source,
          spacing: spacing,
          radius: radius,
          iconSizes: iconSizes,
          durations: durations,
        ),
        isEmpty,
      );
    }
  });

  test('token-ok exempts a Curves reference', () {
    expect(
      scan('final c = Curves.easeIn; // token-ok: matches a native control'),
      isEmpty,
    );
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
