import 'dart:io';

List<String> architectureViolations(String file, String source) {
  final violations = <String>[];
  final own = RegExp('^lib/features/([^/]+)/').firstMatch(file)?.group(1);
  for (final match in RegExp(
    r'''(?:import|export)\s+['"]([^'"]+)['"]''',
  ).allMatches(source)) {
    final raw = match.group(1)!;
    if (raw.startsWith('dart:')) continue;
    final target = raw.startsWith('package:')
        ? 'lib/${raw.split('/').skip(1).join('/')}'
        : File.fromUri(
            File(file).absolute.uri.resolve(raw),
          ).path.replaceAll(r'\', '/');
    if (file.startsWith('lib/core/') &&
        (target.contains('/features/') ||
            target.contains('/demo/') ||
            target.contains('/catalog/'))) {
      violations.add('$file imports $raw: core must not depend on examples');
    }
    final feature = RegExp(
      '/features/([^/]+)/(?:data|domain)/',
    ).firstMatch(target)?.group(1);
    if (own != null && feature != null && own != feature) {
      violations.add('$file imports another feature layer: $raw');
    }
  }
  return violations;
}

void main() {
  final violations = <String>[];
  for (final file
      in Directory('lib')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.endsWith('.dart'))) {
    if (file.path.endsWith('.g.dart') || file.path.endsWith('.freezed.dart')) {
      continue;
    }
    violations.addAll(
      architectureViolations(
        file.path.replaceAll(r'\', '/'),
        file.readAsStringSync(),
      ),
    );
  }
  if (violations.isNotEmpty) {
    stderr.writeln(violations.join('\n'));
    exitCode = 1;
  } else {
    stdout.writeln('Architecture boundaries are valid.');
  }
}
