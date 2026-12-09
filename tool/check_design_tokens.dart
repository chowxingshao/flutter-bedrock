import 'dart:io';

// Enforces the design-token rules (docs/rules/styling.md): spacing, radius,
// colours, font sizes, icon sizes and animation durations in `lib/` come
// from `AppSpacing`, `AppRadius`, `context.appColors`, `AppTextStyles`,
// `AppIconSize` and `AppDuration`, not literals, curves from `AppCurve`, and
// flutter_animate only inside `lib/shared/` and `lib/bootstrap.dart`. A line
// is exempt when it, or the line directly above it, carries
// `// token-ok: <reason>`.

final _spacingCall = RegExp(
  r'(?<![\w.$])(SizedBox(?:\.square|\.fromSize)?|EdgeInsets(?:Directional)?\.\w+)\s*\(',
);
final _radiusCall = RegExp(
  r'(?<![\w.$])(BorderRadius(?:Directional)?\.circular|Radius\.(?:circular|elliptical))\s*\(',
);
final _rawColour = RegExp(
  r'(?<![\w.$])(?:Color(?:\.fromARGB|\.fromRGBO)?\s*\(|Colors\.\w+)',
);
final _number = RegExp(r'(?<![\w.$])\d+(?:\.\d+)?(?![\w.])');
final _sizeArgument = RegExp(r'^\s*(?:width|height|dimension|size)\s*:');
final _tokenOk = RegExp(r'//\s*token-ok\b(?::(.*))?');
final _scaleEntry = RegExp(r'static const double (\w+) = (\d+(?:\.\d+)?);');
final _identifierChar = RegExp(r'[\w$]');
final _fontSize = RegExp(
  r'(?<![\w.$])fontSize\s*:\s*(\d+(?:\.\d+)?)(?![\w.])',
);
final _iconSizeParameter = RegExp(
  r'(?<![\w.$])iconSize\s*:\s*(\d+(?:\.\d+)?)(?![\w.])',
);
final _iconCall = RegExp(r'(?<![\w.$])(AppIcon|Icon)\s*\(');
final _iconSizeArgument = RegExp(r'^\s*size\s*:\s*(\d+(?:\.\d+)?)(?![\w.])');
final _durationParameter = RegExp(
  r'(?<![\w.$])(duration|reverseDuration|transitionDuration|'
  r'reverseTransitionDuration)\s*:\s*(?:const\s+)?Duration\s*\(',
);
final _durationValue = RegExp(
  r'^\s*(milliseconds|seconds)\s*:\s*(\d+)\s*,?\s*$',
);
final _rawCurve = RegExp(r'(?<![\w.$])Curves\.(\w+)');
final _flutterAnimateImport = RegExp(
  r'''^\s*import\s+['"]package:flutter_animate/''',
);
final _durationEntry = RegExp(
  r'static const Duration (\w+) = Duration\(milliseconds: (\d+)\);',
);

/// Reads `static const double name = value;` entries: value → name.
Map<double, String> parseTokenScale(String source) => {
  for (final match in _scaleEntry.allMatches(source))
    double.parse(match.group(2)!): match.group(1)!,
};

/// Reads `static const Duration name = Duration(milliseconds: n);` entries:
/// milliseconds → name.
Map<int, String> parseDurationScale(String source) => {
  for (final match in _durationEntry.allMatches(source))
    int.parse(match.group(2)!): match.group(1)!,
};

/// The milliseconds of a `Duration(...)` argument list that holds exactly one
/// `milliseconds:` or `seconds:` literal, else null.
int? _milliseconds(String arguments) {
  final match = _durationValue.firstMatch(arguments);
  if (match == null) return null;
  final value = int.parse(match.group(2)!);
  return match.group(1) == 'seconds' ? value * 1000 : value;
}

String _describeDurations(Map<int, String> scale) =>
    scale.entries.map((entry) => '${entry.value} ${entry.key}ms').join(', ');

/// Whether [path] (relative, `/`-separated) is checked by the guard.
bool isInTokenScope(String path) =>
    path.startsWith('lib/') &&
    path.endsWith('.dart') &&
    !path.startsWith('lib/shared/theme/') &&
    !path.startsWith('lib/l10n/generated/') &&
    !path.endsWith('.g.dart') &&
    !path.endsWith('.freezed.dart');

class _Frame {
  _Frame.string(this.delimiter, {required this.raw}) : isInterpolation = false;
  _Frame.interpolation() : delimiter = '', raw = false, isInterpolation = true;

  final String delimiter;
  final bool raw;
  final bool isInterpolation;
  int braces = 0;
}

/// Replaces every comment and string-literal character with a space, keeping
/// line breaks, so offsets and line numbers still match [source]. Code inside
/// `${...}` interpolations is kept.
String blankCommentsAndStrings(String source) {
  final out = StringBuffer();
  final stack = <_Frame>[];
  var i = 0;
  void keep(int count) {
    out.write(source.substring(i, i + count));
    i += count;
  }

  void blank(int count) {
    final end = i + count > source.length ? source.length : i + count;
    for (var k = i; k < end; k++) {
      final char = source[k];
      out.write(char == '\n' || char == '\r' ? char : ' ');
    }
    i = end;
  }

  while (i < source.length) {
    final frame = stack.isEmpty ? null : stack.last;
    if (frame == null || frame.isInterpolation) {
      if (source.startsWith('//', i)) {
        final end = source.indexOf('\n', i);
        blank((end == -1 ? source.length : end) - i);
        continue;
      }
      if (source.startsWith('/*', i)) {
        var depth = 0;
        var j = i;
        while (j < source.length) {
          if (source.startsWith('/*', j)) {
            depth++;
            j += 2;
          } else if (source.startsWith('*/', j)) {
            depth--;
            j += 2;
            if (depth == 0) break;
          } else {
            j++;
          }
        }
        blank(j - i);
        continue;
      }
      final raw =
          source[i] == 'r' &&
          i + 1 < source.length &&
          (source[i + 1] == "'" || source[i + 1] == '"') &&
          (i == 0 || !_identifierChar.hasMatch(source[i - 1]));
      final quoteAt = raw ? i + 1 : i;
      final quote = source[quoteAt];
      if (quote == "'" || quote == '"') {
        final delimiter = source.startsWith(quote * 3, quoteAt)
            ? quote * 3
            : quote;
        blank(quoteAt - i + delimiter.length);
        stack.add(_Frame.string(delimiter, raw: raw));
        continue;
      }
      if (frame != null && source[i] == '{') {
        frame.braces++;
        keep(1);
        continue;
      }
      if (frame != null && source[i] == '}') {
        if (frame.braces == 0) {
          stack.removeLast();
          blank(1);
        } else {
          frame.braces--;
          keep(1);
        }
        continue;
      }
      keep(1);
      continue;
    }
    if (!frame.raw && source[i] == r'\') {
      blank(2);
      continue;
    }
    if (source.startsWith(frame.delimiter, i)) {
      blank(frame.delimiter.length);
      stack.removeLast();
      continue;
    }
    if (!frame.raw && source.startsWith(r'${', i)) {
      blank(2);
      stack.add(_Frame.interpolation());
      continue;
    }
    blank(1);
  }
  return out.toString();
}

int _matchingParen(String code, int open) {
  var depth = 0;
  for (var i = open; i < code.length; i++) {
    if (code[i] == '(') {
      depth++;
    } else if (code[i] == ')') {
      depth--;
      if (depth == 0) return i;
    }
  }
  return code.length;
}

/// The depth-0 arguments between [open] and [close]: (offset, text).
List<({int offset, String text})> _arguments(String code, int open, int close) {
  final arguments = <({int offset, String text})>[];
  var depth = 0;
  var start = open + 1;
  for (var i = open + 1; i < close; i++) {
    final char = code[i];
    if (char == '(' || char == '[' || char == '{') {
      depth++;
    } else if (char == ')' || char == ']' || char == '}') {
      depth--;
    } else if (char == ',' && depth == 0) {
      arguments.add((offset: start, text: code.substring(start, i)));
      start = i + 1;
    }
  }
  arguments.add((offset: start, text: code.substring(start, close)));
  return arguments;
}

String _format(double value) =>
    value == value.roundToDouble() ? value.toInt().toString() : '$value';

String _describe(Map<double, String> scale) => scale.entries
    .map((entry) => '${entry.value} ${_format(entry.key)}')
    .join(', ');

/// Violations in one file, as `'<file>:<line>: <message>'`.
List<String> tokenViolations(
  String file,
  String source, {
  required Map<double, String> spacing,
  required Map<double, String> radius,
  required Map<double, String> iconSizes,
  required Map<int, String> durations,
}) {
  final code = blankCommentsAndStrings(source);
  final lines = source.split('\n');
  final violations = <String>[];
  final exempt = <int>{};
  for (var index = 0; index < lines.length; index++) {
    final marker = _tokenOk.firstMatch(lines[index]);
    if (marker == null) continue;
    if ((marker.group(1) ?? '').trim().isEmpty) {
      violations.add(
        '$file:${index + 1}: token-ok needs a reason: // token-ok: <why>',
      );
      continue;
    }
    exempt
      ..add(index + 1)
      ..add(index + 2);
  }

  final reported = <int>{};
  void report(int offset, String message) {
    final line = '\n'.allMatches(code.substring(0, offset)).length + 1;
    if (exempt.contains(line) || !reported.add(offset)) return;
    violations.add('$file:$line: $message');
  }

  void checkCalls(RegExp call, Map<double, String> scale, String tokens) {
    for (final match in call.allMatches(code)) {
      final name = match.group(1)!;
      final open = match.end - 1;
      final close = _matchingParen(code, open);
      for (final argument in _arguments(code, open, close)) {
        if (name.startsWith('SizedBox') &&
            !_sizeArgument.hasMatch(argument.text)) {
          continue;
        }
        for (final number in _number.allMatches(argument.text)) {
          final literal = number.group(0)!;
          final value = double.parse(literal);
          if (value == 0) continue;
          final token = scale[value];
          report(
            argument.offset + number.start,
            token != null
                ? '$name uses $literal; use $tokens.$token'
                : '$name uses $literal, which is not on the $tokens scale '
                      '(${_describe(scale)}); add a token or justify it with '
                      '// token-ok: <reason>',
          );
        }
      }
    }
  }

  checkCalls(_spacingCall, spacing, 'AppSpacing');
  checkCalls(_radiusCall, radius, 'AppRadius');
  for (final match in _rawColour.allMatches(code)) {
    final name = match.group(0)!.replaceAll(RegExp(r'\s*\($'), '');
    if (name == 'Colors.transparent') continue;
    report(match.start, '$name is a raw colour; use a context.appColors token');
  }
  for (final match in _fontSize.allMatches(code)) {
    final literal = match.group(1)!;
    if (double.parse(literal) == 0) continue;
    report(
      match.start,
      'fontSize uses $literal; use an AppTextStyles / '
      'Theme.of(context).textTheme style',
    );
  }

  void reportIconSize(String label, String literal, int offset) {
    final value = double.parse(literal);
    if (value == 0) return;
    final token = iconSizes[value];
    report(
      offset,
      token != null
          ? '$label uses $literal; use AppIconSize.$token'
          : '$label uses $literal, which is not on the AppIconSize scale '
                '(${_describe(iconSizes)}); add a token or justify it with '
                '// token-ok: <reason>',
    );
  }

  for (final match in _iconCall.allMatches(code)) {
    final name = match.group(1)!;
    final open = match.end - 1;
    final close = _matchingParen(code, open);
    for (final argument in _arguments(code, open, close)) {
      final size = _iconSizeArgument.firstMatch(argument.text);
      if (size == null) continue;
      reportIconSize(
        '$name size',
        size.group(1)!,
        argument.offset + argument.text.indexOf('size'),
      );
    }
  }
  for (final match in _iconSizeParameter.allMatches(code)) {
    reportIconSize('iconSize', match.group(1)!, match.start);
  }

  for (final match in _durationParameter.allMatches(code)) {
    final parameter = match.group(1)!;
    final open = match.end - 1;
    final close = _matchingParen(code, open);
    final milliseconds = _milliseconds(code.substring(open + 1, close));
    if (milliseconds == 0) continue;
    final token = milliseconds == null ? null : durations[milliseconds];
    report(
      match.start,
      token != null
          ? '$parameter uses a Duration literal; use AppDuration.$token'
          : '$parameter uses a Duration literal that is not on the '
                'AppDuration scale (${_describeDurations(durations)}); add a '
                'token or justify it with // token-ok: <reason>',
    );
  }
  for (final match in _rawCurve.allMatches(code)) {
    report(
      match.start,
      'Curves.${match.group(1)} is a raw curve; use an AppCurve token',
    );
  }

  // Import URIs are string literals, which `code` blanks, so this reads the
  // raw lines (a commented-out import starts with `//` and never matches).
  if (!file.startsWith('lib/shared/') && file != 'lib/bootstrap.dart') {
    var offset = 0;
    for (final line in lines) {
      if (_flutterAnimateImport.hasMatch(line)) {
        report(
          offset,
          'flutter_animate is imported outside lib/shared; use the shared '
          'motion widgets (AppReveal, lib/shared/widgets/motion)',
        );
      }
      offset += line.length + 1;
    }
  }
  return violations;
}

/// Every violation under `root/lib`, sorted.
List<String> scanTree(Directory root) {
  String read(String path) => File('${root.path}/$path').readAsStringSync();
  final spacing = parseTokenScale(
    read('lib/shared/theme/resources/app_spacing.dart'),
  );
  final radius = parseTokenScale(
    read('lib/shared/theme/resources/app_radius.dart'),
  );
  final iconSizes = parseTokenScale(
    read('lib/shared/theme/resources/app_icon_size.dart'),
  );
  final durations = parseDurationScale(
    read('lib/shared/theme/resources/app_duration.dart'),
  );
  final rootPath = root.absolute.path.replaceAll(r'\', '/');
  final violations = <String>[];
  for (final file in Directory(
    '${root.path}/lib',
  ).listSync(recursive: true).whereType<File>()) {
    final path = file.absolute.path
        .replaceAll(r'\', '/')
        .substring(rootPath.length + 1);
    if (!isInTokenScope(path)) continue;
    violations.addAll(
      tokenViolations(
        path,
        file.readAsStringSync(),
        spacing: spacing,
        radius: radius,
        iconSizes: iconSizes,
        durations: durations,
      ),
    );
  }
  return violations..sort();
}

void main() {
  final violations = scanTree(Directory.current);
  if (violations.isEmpty) {
    stdout.writeln(
      'Design tokens clean: no raw spacing, radius, colours, font sizes, '
      'icon sizes, animation durations, raw curves or stray flutter_animate '
      'imports.',
    );
    return;
  }
  stderr
    ..writeln(violations.join('\n'))
    ..writeln(
      '\n${violations.length} design-token violation(s). '
      'See docs/rules/styling.md.',
    );
  exitCode = 1;
}
