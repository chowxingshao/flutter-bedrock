import 'dart:io';

import 'name_validation.dart';

String _className(String value) => value
    .split('_')
    .map((part) => '${part[0].toUpperCase()}${part.substring(1)}')
    .join();
void _validate(String value) {
  if (!RegExp(r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$').hasMatch(value) ||
      reservedNames.contains(value)) {
    throw const FormatException('Names must use lower_snake_case.');
  }
}

String _package(Directory root) => RegExp(
  r'^name:\s*(\w+)',
  multiLine: true,
).firstMatch(File('${root.path}/pubspec.yaml').readAsStringSync())!.group(1)!;
String _sortImports(String source) {
  final pattern = RegExp(r'^import .+;\r?\n', multiLine: true);
  final directives =
      pattern.allMatches(source).map((match) => match.group(0)!).toList()
        ..sort();
  return '${directives.join()}\n${source.replaceAll(pattern, '').trimLeft()}';
}

void _checkTargets(Directory root, Map<String, String> files) {
  for (final name in files.keys) {
    var target = File('${root.path}/$name').parent;
    while (target.path.length >= root.path.length) {
      if (FileSystemEntity.isLinkSync(target.path)) {
        throw StateError('Refusing linked target: $name');
      }
      if (target.path == root.path) break;
      target = target.parent;
    }
    if (FileSystemEntity.typeSync('${root.path}/$name', followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw StateError('Refusing to overwrite $name');
    }
  }
}

Map<String, String> generateFeature(
  Directory root,
  String plural,
  String singular,
) {
  _validate(plural);
  _validate(singular);
  final entity = _className(singular);
  final feature = _className(plural);
  final package = _package(root);
  final base = 'lib/features/$plural';
  final files = <String, String>{
    '$base/domain/$singular.dart':
        '''
class $entity {
  const $entity({required this.id,required this.name});
  final String id;
  final String name;
}
''',
    '$base/domain/${plural}_repository.dart':
        '''
import 'package:$package/core/utils/typedefs.dart';
import 'package:$package/features/$plural/domain/$singular.dart';
abstract interface class ${feature}Repository {
  FutureResult<List<$entity>> getAll();
  FutureResult<$entity> getById(String id);
}
''',
    '$base/data/sample_${plural}_repository.dart':
        '''
import 'package:$package/core/error/app_exception.dart';
import 'package:$package/core/result/result.dart';
import 'package:$package/core/utils/typedefs.dart';
import 'package:$package/features/$plural/domain/$singular.dart';
import 'package:$package/features/$plural/domain/${plural}_repository.dart';
class Sample${feature}Repository implements ${feature}Repository {
  @override FutureResult<List<$entity>> getAll() async => const Success([]);
  @override FutureResult<$entity> getById(String id) async => const Failure(NotFoundException('No record exists',code:'NOT_FOUND'));
}
''',
    '$base/presentation/${plural}_controller.dart':
        '''
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:$package/core/result/result.dart';
import 'package:$package/features/$plural/data/sample_${plural}_repository.dart';
import 'package:$package/features/$plural/domain/${plural}_repository.dart';
import 'package:$package/features/$plural/domain/$singular.dart';
final ${plural}RepositoryProvider=Provider<${feature}Repository>((ref)=>Sample${feature}Repository());
final ${plural}ControllerProvider=FutureProvider<List<$entity>>((ref) async {
  final result=await ref.watch(${plural}RepositoryProvider).getAll();
  return switch(result){Success(:final value)=>value,Failure(:final error)=>throw error};
});
''',
    '$base/presentation/${plural}_screen.dart':
        '''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:$package/features/$plural/presentation/${plural}_controller.dart';
import 'package:$package/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
class ${feature}Screen extends ConsumerWidget {
  const ${feature}Screen({required this.title,required this.errorLabel,required this.emptyLabel,super.key});
  final String title;
  final String errorLabel;
  final String emptyLabel;
  @override Widget build(BuildContext context,WidgetRef ref)=>AppScaffold(title:title,
    body:ref.watch(${plural}ControllerProvider).when(loading:()=>const Center(child:CircularProgressIndicator()),
      error:(error,stack)=>Text(errorLabel),data:(items)=>items.isEmpty?Text(emptyLabel):ListView(
        children:[for(final item in items) ListTile(title:Text(item.name))])));
}
''',
    'test/features/$plural/${plural}_repository_test.dart':
        '''
import 'package:flutter_test/flutter_test.dart';
import 'package:$package/core/result/result.dart';
import 'package:$package/features/$plural/data/sample_${plural}_repository.dart';
void main(){test('sample repository starts empty',() async {
  expect((await Sample${feature}Repository().getAll()).valueOrNull,isEmpty);
});}
''',
  };
  _checkTargets(root, files);
  return files.map((path, source) => MapEntry(path, _sortImports(source)));
}

Map<String, String> generateComponent(Directory root, String name) {
  _validate(name);
  final type = _className(name);
  final files = {
    'lib/shared/widgets/$name/$name.dart':
        '''
import 'package:flutter/material.dart';
/// Thin themed composition; pass localized content from the feature.
class $type extends StatelessWidget {
  const $type({required this.child,super.key});
  final Widget child;
  @override Widget build(BuildContext context)=>Card(child:child);
}
''',
  };
  _checkTargets(root, files);
  return files.map((path, source) => MapEntry(path, _sortImports(source)));
}

void main(List<String> args) {
  if (args.length < 2) {
    throw const FormatException(
      'Usage: generate.dart feature <plural> <singular> | component <name>',
    );
  }
  final root = Directory.current;
  final files = switch (args.first) {
    'feature' when args.length == 3 => generateFeature(root, args[1], args[2]),
    'component' when args.length == 2 => generateComponent(root, args[1]),
    _ => throw const FormatException('Invalid generator arguments'),
  };
  for (final entry in files.entries) {
    final file = File('${root.path}/${entry.key}');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(entry.value);
    stdout.writeln(entry.key);
  }
  stdout.writeln(
    'Next: format generated files; add localized labels; register route/navigation; replace sample repository; run analyze and tests.',
  );
}
