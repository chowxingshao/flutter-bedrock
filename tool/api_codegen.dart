import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';

/// Reproducible optional client generation; normal app setup uses committed output.
Future<void> main(List<String> args) async {
  final root = Directory.current.absolute;
  final lock =
      jsonDecode(File('tool/api_codegen.lock.json').readAsStringSync())
          as Map<String, dynamic>;
  final version = lock['version']! as String;
  final cache = Directory('.tool-cache')..createSync(recursive: true);
  final jar = File('${cache.path}/openapi-generator-cli-$version.jar');
  if (!jar.existsSync()) {
    final http = HttpClient();
    try {
      final response = await (await http.getUrl(
        Uri.parse(
          'https://repo1.maven.org/maven2/org/openapitools/openapi-generator-cli/$version/openapi-generator-cli-$version.jar',
        ),
      )).close();
      if (response.statusCode != 200) {
        throw HttpException(
          'Generator download failed: ${response.statusCode}',
        );
      }
      await response.pipe(jar.openWrite());
    } finally {
      http.close();
    }
  }
  if (sha256.convert(await jar.readAsBytes()).toString() != lock['sha256']) {
    throw StateError('Generator checksum mismatch');
  }
  final temporary = await Directory.systemTemp.createTemp('bedrock-api-');
  Future<void> run(
    String executable,
    List<String> arguments, {
    String? cwd,
  }) async {
    final result = await Process.run(
      executable,
      arguments,
      workingDirectory: cwd ?? root.path,
    );
    if (result.exitCode != 0) {
      throw ProcessException(
        executable,
        arguments,
        '${result.stdout}\n${result.stderr}',
        result.exitCode,
      );
    }
  }

  try {
    await run('java', [
      '-jar',
      jar.absolute.path,
      'generate',
      '-i',
      'openapi/openapi.yaml',
      '-g',
      'dart-dio',
      '-c',
      'openapi/generator-config.yaml',
      '-o',
      temporary.path,
      '--global-property',
      'apiTests=false,modelTests=false,apiDocs=false,modelDocs=false',
    ]);
    final pubspec = File('${temporary.path}/pubspec.yaml');
    var yaml = pubspec
        .readAsStringSync()
        .replaceAll('>=3.5.0 <4.0.0', '>=3.11.4 <4.0.0')
        .replaceAll("json_annotation: '^4.9.0'", "json_annotation: '^4.11.0'")
        .replaceAll('build_runner: any', 'build_runner: 2.15.1')
        .replaceAll("json_serializable: '^6.9.3'", 'json_serializable: 6.13.0');
    yaml +=
        '\ndependency_overrides:\n  analyzer: 9.0.0\n  dart_style: 3.1.3\n  source_helper: 1.3.13\n';
    pubspec.writeAsStringSync(yaml);
    final existingLock = File('packages/bedrock_api/pubspec.lock');
    if (existingLock.existsSync()) {
      existingLock.copySync('${temporary.path}/pubspec.lock');
    }
    await run(Platform.resolvedExecutable, ['pub', 'get'], cwd: temporary.path);
    await run(Platform.resolvedExecutable, [
      'run',
      'build_runner',
      'build',
      '--delete-conflicting-outputs',
    ], cwd: temporary.path);
    await run(Platform.resolvedExecutable, [
      'format',
      'lib',
    ], cwd: temporary.path);
    final generated = <String, File>{
      'pubspec.yaml': pubspec,
      'pubspec.lock': File('${temporary.path}/pubspec.lock'),
    };
    for (final file in Directory(
      '${temporary.path}/lib',
    ).listSync(recursive: true).whereType<File>()) {
      generated[file.path
              .substring(temporary.path.length + 1)
              .replaceAll(r'\', '/')] =
          file;
    }
    final target = Directory('packages/bedrock_api');
    final differences = <String>[];
    for (final entry in generated.entries) {
      final dest = File('${target.path}/${entry.key}');
      final actual = dest.existsSync()
          ? dest.readAsStringSync().replaceAll('\r\n', '\n')
          : null;
      final expected = entry.value.readAsStringSync().replaceAll('\r\n', '\n');
      if (actual != expected) {
        differences.add(entry.key);
        if (!args.contains('--check')) {
          dest.parent.createSync(recursive: true);
          dest.writeAsStringSync(expected);
        }
      }
    }
    for (final file in Directory(
      '${target.path}/lib',
    ).listSync(recursive: true).whereType<File>()) {
      final relative = file.path
          .substring(target.path.length + 1)
          .replaceAll(r'\', '/');
      if (!generated.containsKey(relative)) {
        differences.add(relative);
        if (!args.contains('--check')) file.deleteSync();
      }
    }
    if (args.contains('--check') && differences.isNotEmpty) {
      stderr.writeln('Generated output differs: ${differences.join(', ')}');
      exitCode = 1;
    } else {
      stdout.writeln(
        args.contains('--check')
            ? 'Generated output is current.'
            : 'Generated API updated.',
      );
    }
  } finally {
    // This directory was created by this invocation; never delete an arbitrary user path.
    final resolved = temporary.resolveSymbolicLinksSync();
    if (resolved.startsWith(Directory.systemTemp.resolveSymbolicLinksSync()) &&
        temporary.path
            .split(Platform.pathSeparator)
            .last
            .startsWith('bedrock-api-')) {
      temporary.deleteSync(recursive: true);
    }
  }
}
