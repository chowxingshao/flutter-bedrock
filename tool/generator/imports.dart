final _import = RegExp(r'''^import\s+['"]''');
final _dartImport = RegExp(r'''^import\s+['"]dart:''');
final _packageImport = RegExp(r'''^import\s+['"]package:''');

/// The line ending [source] uses: CRLF if it has any, otherwise LF.
String newlineOf(String source) => source.contains('\r\n') ? '\r\n' : '\n';

int _section(String line) => _dartImport.hasMatch(line)
    ? 0
    : _packageImport.hasMatch(line)
    ? 1
    : 2;

/// Sorts the contiguous block of single-line imports that starts at the first
/// import: `dart:`, then `package:`, then relative, each alphabetical and
/// separated by a blank line (the `directives_ordering` lint). Lines before
/// and after the block are untouched.
String sortImportBlock(String source) {
  final newline = newlineOf(source);
  final lines = source.split(newline);
  final start = lines.indexWhere(_import.hasMatch);
  if (start == -1) return source;
  var end = start;
  while (end < lines.length &&
      (_import.hasMatch(lines[end]) || lines[end].trim().isEmpty)) {
    end++;
  }
  while (end > start && lines[end - 1].trim().isEmpty) {
    end--;
  }
  final imports =
      lines
          .sublist(start, end)
          .where((line) => line.trim().isNotEmpty)
          .toSet()
          .toList()
        ..sort((a, b) {
          final bySection = _section(a).compareTo(_section(b));
          return bySection != 0 ? bySection : a.compareTo(b);
        });
  final block = <String>[];
  for (var i = 0; i < imports.length; i++) {
    if (i > 0 && _section(imports[i]) != _section(imports[i - 1])) {
      block.add('');
    }
    block.add(imports[i]);
  }
  return [
    ...lines.sublist(0, start),
    ...block,
    ...lines.sublist(end),
  ].join(newline);
}
