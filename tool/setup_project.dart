import 'dart:convert';
import 'dart:io';

import 'name_validation.dart';

class ProjectEdit {
  const ProjectEdit(this.path, this.content, {this.destination});
  final String path;
  final String content;
  final String? destination;
}

List<ProjectEdit> planProjectRename(
  Directory root, {
  required String name,
  required String displayName,
  required String androidId,
  required String iosId,
}) {
  if (!RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$').hasMatch(name) ||
      reservedNames.contains(name)) {
    throw const FormatException('Use a lower_snake_case Dart package name.');
  }
  final identifier = RegExp(
    r'^[A-Za-z][A-Za-z0-9]*(?:[.][A-Za-z][A-Za-z0-9]*){2,}$',
  );
  if (!identifier.hasMatch(androidId) ||
      !identifier.hasMatch(iosId) ||
      androidId.split('.').any(reservedNames.contains) ||
      iosId.split('.').any(reservedNames.contains)) {
    throw const FormatException(
      'Use reverse-domain identifiers with at least three segments.',
    );
  }
  if (displayName.trim().isEmpty || displayName.contains(RegExp(r'[\r\n]'))) {
    throw const FormatException('Display name must be a single nonempty line.');
  }
  final pubspec = File('${root.path}/pubspec.yaml');
  final original = RegExp(
    r'^name:\s*(\w+)',
    multiLine: true,
  ).firstMatch(pubspec.readAsStringSync())?.group(1);
  if (original == null) {
    throw const FormatException('Cannot identify source package.');
  }
  final edits = <ProjectEdit>[];
  final excluded = {
    '.git',
    '.dart_tool',
    '.superpowers',
    '.tool-cache',
    'build',
    'packages',
    '.gradle',
    '.symlinks',
    'Pods',
  };
  final contractFile = File('${root.path}/tool/native_contract.json');
  String? oldScheme;
  if (contractFile.existsSync()) {
    final contract =
        jsonDecode(contractFile.readAsStringSync()) as Map<String, dynamic>;
    final deepLinks = contract['deepLinks'];
    if (deepLinks is Map<String, dynamic>) {
      oldScheme = deepLinks['scheme'] as String?;
    }
  }
  // URL schemes allow letters, digits, `+`, `-` and `.`, not `_`.
  final newScheme = name.replaceAll('_', '');
  void visit(Directory dir) {
    for (final entity in dir.listSync(followLinks: false)) {
      final relative = entity.path
          .substring(root.path.length + 1)
          .replaceAll(r'\', '/');
      if (excluded.contains(relative.split('/').last)) continue;
      if (entity is Link) {
        throw FormatException('Refusing symbolic link: $relative');
      }
      if (entity is Directory) {
        if (!excluded.contains(
          entity.uri.pathSegments.where((s) => s.isNotEmpty).last,
        )) {
          visit(entity);
        }
        continue;
      }
      if (entity is! File) continue;
      if (!(relative == 'tool/native_contract.json' ||
          relative.endsWith('.dart') ||
          relative.endsWith('.arb') ||
          relative.endsWith('.plist') ||
          relative.endsWith('.pbxproj') ||
          relative.endsWith('.kt') ||
          relative.endsWith('.kts') ||
          relative.endsWith('.xml') ||
          relative == 'pubspec.yaml')) {
        continue;
      }
      final before = entity.readAsStringSync();
      var after = before
          .replaceAll('package:$original/', 'package:$name/')
          .replaceAll("'$original.", "'$name.");
      if (relative == 'pubspec.yaml') {
        after = after.replaceFirst(
          RegExp('^name:.*', multiLine: true),
          'name: $name',
        );
      }
      if (relative.startsWith('android/')) {
        after = after.replaceAll('com.example.flutterbedrock', androidId);
        after = after.replaceAll(
          'Flutter Bedrock',
          const HtmlEscape(HtmlEscapeMode.attribute).convert(displayName),
        );
      }
      // Before the generic `<string>$original</string>` rewrite below: when
      // the old scheme equals the old package name (a second rename), that
      // rewrite would otherwise turn the scheme into the new package name,
      // `_` included. Only the CFBundleURLSchemes entry is the scheme.
      if (relative == 'ios/Runner/Info.plist' &&
          oldScheme != null &&
          oldScheme != newScheme) {
        after = after.replaceAllMapped(
          RegExp(
            r'(<key>CFBundleURLSchemes</key>\s*<array>(?:\s*<string>[^<]*</string>)*?\s*)'
            '<string>${RegExp.escape(oldScheme)}</string>',
          ),
          (match) => '${match[1]}<string>$newScheme</string>',
        );
      }
      if (relative.startsWith('ios/')) {
        after = after
            .replaceAll('com.example.flutterbedrock', iosId)
            .replaceAll('<string>$original</string>', '<string>$name</string>')
            .replaceAll(
              'Flutter Bedrock',
              const HtmlEscape().convert(displayName),
            );
      }
      if (relative.endsWith('.arb')) {
        final map = jsonDecode(after) as Map<String, dynamic>;
        map['appTitle'] = displayName;
        after = '${const JsonEncoder.withIndent('  ').convert(map)}\n';
      }
      if (oldScheme != null && oldScheme != newScheme) {
        if (relative == 'android/app/src/main/AndroidManifest.xml') {
          after = after.replaceAll(
            'android:scheme="$oldScheme"',
            'android:scheme="$newScheme"',
          );
        }
        if (relative == 'tool/native_contract.json') {
          after = after.replaceAll(
            '"scheme": "$oldScheme"',
            '"scheme": "$newScheme"',
          );
        }
      }
      String? destination;
      if (relative.startsWith(
        'android/app/src/main/kotlin/com/example/flutterbedrock/',
      )) {
        destination = relative.replaceFirst(
          'com/example/flutterbedrock',
          androidId.replaceAll('.', '/'),
        );
        if (destination != relative &&
            File('${root.path}/$destination').existsSync()) {
          throw FormatException('Destination exists: $destination');
        }
      }
      if (before != after || (destination != null && destination != relative)) {
        edits.add(ProjectEdit(relative, after, destination: destination));
      }
    }
  }

  visit(root);
  return edits;
}

void main(List<String> args) {
  String value(String key) {
    final index = args.indexOf('--$key');
    if (index < 0 || index + 1 >= args.length) {
      throw FormatException('Missing --$key');
    }
    return args[index + 1];
  }

  final root = Directory.current;
  final edits = planProjectRename(
    root,
    name: value('name'),
    displayName: value('display-name'),
    androidId: value('android-id'),
    iosId: value('ios-id'),
  );
  for (final edit in edits) {
    stdout.writeln(
      '${edit.path}${edit.destination == null ? '' : ' -> ${edit.destination}'}',
    );
  }
  if (!args.contains('--apply')) {
    stdout.writeln('Dry run only. Add --apply to write these changes.');
    return;
  }
  // All validation and collision checks finish before the first write.
  for (final edit in edits) {
    final output = File('${root.path}/${edit.destination ?? edit.path}');
    output.parent.createSync(recursive: true);
    output.writeAsStringSync(edit.content);
    if (edit.destination != null && edit.destination != edit.path) {
      File('${root.path}/${edit.path}').deleteSync();
    }
  }
  stdout.writeln(
    'Renamed. Run pub get, fix import ordering, regenerate localization/code, replace launcher icons, then analyze and test.',
  );
  stdout.writeln(
    'Deep links now use the scheme ${value('name').replaceAll('_', '')}://app/…; set '
    'deepLinks.httpsHost in tool/native_contract.json and the Android '
    'manifest to your domain (docs/deep-links.md).',
  );
  stdout.writeln(
    'Install the git hooks: dart run tool/install_hooks.dart '
    '(docs/contributing.md).',
  );
}
