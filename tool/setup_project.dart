import 'dart:convert';
import 'dart:io';

import 'name_validation.dart';

class ProjectEdit {
  const ProjectEdit(this.path, this.content, {this.destination});
  final String path;
  final String content;
  final String? destination;
}

/// The display name and deep-link scheme of each flavor after a rename to
/// [displayName] with the base [scheme].
Map<String, ({String displayName, String scheme})> flavorIdentity({
  required String displayName,
  required String scheme,
}) => {
  'dev': (displayName: '$displayName Dev', scheme: '${scheme}dev'),
  'staging': (displayName: '$displayName Stg', scheme: '${scheme}stg'),
  'prod': (displayName: displayName, scheme: scheme),
};

/// [text] with [flavor]'s Gradle block set to [identity].
String _rewriteGradleFlavor(
  String text,
  String flavor,
  ({String displayName, String scheme}) identity,
) => text.replaceFirstMapped(
  RegExp('(create\\("${RegExp.escape(flavor)}"\\)\\s*\\{)([^}]*)(\\})'),
  (block) {
    final body = block[2]!
        .replaceFirstMapped(
          RegExp(r'(resValue\("string",\s*"app_name",\s*")[^"]*(")'),
          (m) => '${m[1]}${identity.displayName}${m[2]}',
        )
        .replaceFirstMapped(
          RegExp(r'(manifestPlaceholders\["deepLinkScheme"\]\s*=\s*")[^"]*(")'),
          (m) => '${m[1]}${identity.scheme}${m[2]}',
        );
    return '${block[1]}$body${block[3]}';
  },
);

/// [text] (one flavor's xcconfig) with its name and scheme set to [identity].
String _rewriteXcconfig(
  String text,
  ({String displayName, String scheme}) identity,
) => text
    .replaceFirst(
      RegExp(r'^APP_DISPLAY_NAME[ \t]*=[^\r\n]*', multiLine: true),
      'APP_DISPLAY_NAME = ${identity.displayName}',
    )
    .replaceFirst(
      RegExp(r'^DEEP_LINK_SCHEME[ \t]*=[^\r\n]*', multiLine: true),
      'DEEP_LINK_SCHEME = ${identity.scheme}',
    );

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
  // The name is written unescaped into Gradle resValue, the xcconfig files
  // and native_contract.json, so it is limited to letters and digits (any
  // script), single spaces between characters, `.` and `-`.
  if (!RegExp(
    r'^[\p{L}\p{N}](?:[\p{L}\p{N}.\-]|[ ](?=[\p{L}\p{N}.\-]))*$',
    unicode: true,
  ).hasMatch(displayName)) {
    throw const FormatException(
      'Display name may use letters, digits, single spaces, "." and "-", '
      'and must start with a letter or digit and not end with a space.',
    );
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
  final newScheme = newSchemeOf(name);
  final identities = flavorIdentity(
    displayName: displayName,
    scheme: newScheme,
  );
  final xcconfigFlavor = RegExp(
    r'^ios/Flutter/(?:Debug|Release|Profile)-(\w+)\.xcconfig$',
  );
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
          relative.endsWith('.xcconfig') ||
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
      if (relative == 'android/app/build.gradle.kts') {
        for (final MapEntry(key: flavor, value: identity)
            in identities.entries) {
          after = _rewriteGradleFlavor(after, flavor, identity);
        }
      }
      final xcFlavor = xcconfigFlavor.firstMatch(relative)?.group(1);
      if (xcFlavor != null && identities[xcFlavor] != null) {
        after = _rewriteXcconfig(after, identities[xcFlavor]!);
      }
      if (relative == 'tool/native_contract.json') {
        final contract = jsonDecode(after) as Map<String, dynamic>;
        final flavors = contract['flavors'];
        if (flavors is Map<String, dynamic>) {
          for (final MapEntry(key: flavor, value: identity)
              in identities.entries) {
            final entry = flavors[flavor];
            if (entry is Map<String, dynamic>) {
              entry['displayName'] = identity.displayName;
              entry['deepLinkScheme'] = identity.scheme;
            }
          }
          after = '${const JsonEncoder.withIndent('  ').convert(contract)}\n';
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
    'Renamed. Run pub get, fix import ordering, regenerate localization/code, replace assets/logo/app-logo*.png and run dart run flutter_launcher_icons, then analyze and test.',
  );
  stdout.writeln(
    'Deep links now use the schemes ${newSchemeOf(value('name'))}dev://, '
    '${newSchemeOf(value('name'))}stg:// and ${newSchemeOf(value('name'))}://; '
    "set each flavor's linkHost in tool/native_contract.json, "
    'android/app/build.gradle.kts and ios/Flutter/*-<flavor>.xcconfig '
    '(docs/deep-links.md).',
  );
  stdout.writeln(
    'Install the git hooks: dart run tool/install_hooks.dart '
    '(docs/contributing.md).',
  );
}

/// The base deep-link scheme for a package [name]. URL schemes allow
/// letters, digits, `+`, `-` and `.`, not `_`.
String newSchemeOf(String name) => name.replaceAll('_', '');
