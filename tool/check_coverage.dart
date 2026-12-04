import 'dart:convert';
import 'dart:io';

// Line coverage of handwritten code, from an lcov report, with an optional
// floor. Generated code (*.g.dart, *.freezed.dart, lib/l10n/generated/) is
// excluded so codegen cannot move the number either way.
//
// Usage:
//   flutter test --coverage
//   dart run tool/check_coverage.dart [--min <percent>] [<lcov path>]
//
// Exits 1 when the report is missing or empty, or below --min.

/// Hit and total instrumented lines.
class CoverageSummary {
  const CoverageSummary(this.hit, this.total);

  final int hit;
  final int total;

  double get percent => total == 0 ? 0 : 100 * hit / total;
}

/// Whether [path] (any separator style, relative or absolute) is generated.
bool isGeneratedSource(String path) {
  final normalized = '/${path.replaceAll(r'\', '/')}';
  return normalized.endsWith('.g.dart') ||
      normalized.endsWith('.freezed.dart') ||
      normalized.endsWith('.steps.dart') ||
      normalized.contains('/lib/l10n/generated/');
}

/// Sums `DA:` records of non-generated `SF:` sections.
CoverageSummary summarizeLcov(String lcov) {
  var hit = 0;
  var total = 0;
  var skip = false;
  for (final raw in const LineSplitter().convert(lcov)) {
    final line = raw.trim();
    if (line.startsWith('SF:')) {
      skip = isGeneratedSource(line.substring(3));
    } else if (line == 'end_of_record') {
      skip = false;
    } else if (line.startsWith('DA:') && !skip) {
      final parts = line.substring(3).split(',');
      if (parts.length < 2) continue;
      total++;
      if ((int.tryParse(parts[1]) ?? 0) > 0) hit++;
    }
  }
  return CoverageSummary(hit, total);
}

String describeCoverage(CoverageSummary summary) =>
    'Coverage: ${summary.percent.toStringAsFixed(1)}% '
    '(${summary.hit}/${summary.total} lines, generated code excluded)';

/// 0 when [summary] is non-empty and at or above [minimum] (null: no floor).
int coverageExitCode(CoverageSummary summary, double? minimum) {
  if (summary.total == 0) return 1;
  if (minimum != null && summary.percent < minimum) return 1;
  return 0;
}

/// Reads [path], prints the summary to [out], explains failures on [err].
int checkCoverageFile(
  String path, {
  required StringSink out,
  required StringSink err,
  double? minimum,
}) {
  final file = File(path);
  if (!file.existsSync()) {
    err.writeln('No coverage report at $path. Run flutter test --coverage.');
    return 1;
  }
  final summary = summarizeLcov(file.readAsStringSync());
  if (summary.total == 0) {
    err.writeln('$path has no instrumented lines.');
    return 1;
  }
  out.writeln(describeCoverage(summary));
  final code = coverageExitCode(summary, minimum);
  if (code != 0) {
    err.writeln(
      'Coverage ${summary.percent.toStringAsFixed(2)}% is below the '
      '${minimum!.toStringAsFixed(2)}% floor. Add tests for the code you '
      'changed (see docs/testing.md).',
    );
  }
  return code;
}

void main(List<String> args) {
  double? minimum;
  var path = 'coverage/lcov.info';
  for (var i = 0; i < args.length; i++) {
    if (args[i] == '--min' && i + 1 < args.length) {
      minimum = double.parse(args[++i]);
    } else {
      path = args[i];
    }
  }
  final out = StringBuffer();
  exitCode = checkCoverageFile(path, minimum: minimum, out: out, err: stderr);
  stdout.write(out);
  final summaryFile = Platform.environment['GITHUB_STEP_SUMMARY'];
  if (summaryFile != null && out.isNotEmpty) {
    File(
      summaryFile,
    ).writeAsStringSync(
      '### ${out.toString().trim()}\n',
      mode: FileMode.append,
    );
  }
}
