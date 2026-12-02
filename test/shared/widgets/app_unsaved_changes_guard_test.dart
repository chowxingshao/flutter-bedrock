import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_unsaved_changes_guard.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

/// A home screen that pushes a guarded page and records its pop result.
class _Host extends StatefulWidget {
  const _Host({required this.dirty, this.busy = false});
  final bool dirty;
  final bool busy;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? result = 'not popped';

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Column(
      children: [
        Text('result: $result'),
        TextButton(
          onPressed: () async {
            final value = await Navigator.of(context).push<Object?>(
              MaterialPageRoute(
                builder: (_) => AppUnsavedChangesGuard(
                  dirty: widget.dirty,
                  busy: widget.busy,
                  child: const Scaffold(body: Text('form')),
                ),
              ),
            );
            setState(() => result = value);
          },
          child: const Text('open'),
        ),
      ],
    ),
  );
}

Future<void> _open(
  WidgetTester tester, {
  required bool dirty,
  bool busy = false,
}) async {
  await pumpApp(tester, _Host(dirty: dirty, busy: busy));
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _systemBack(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('a clean form leaves without asking', (tester) async {
    await _open(tester, dirty: false);
    await _systemBack(tester);
    expect(find.text('form'), findsNothing);
    expect(find.text('Discard changes?'), findsNothing);
  });

  testWidgets('a dirty form asks; closing the dialog keeps editing', (
    tester,
  ) async {
    await _open(tester, dirty: true);
    await _systemBack(tester);
    expect(find.text('Discard changes?'), findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Discard changes?'), findsNothing);
    expect(find.text('form'), findsOneWidget);
  });

  testWidgets('Discard leaves with a null result', (tester) async {
    await _open(tester, dirty: true);
    await _systemBack(tester);
    await tester.tap(find.text('Discard'));
    await tester.pumpAndSettle();
    expect(find.text('form'), findsNothing);
    expect(find.text('result: null'), findsOneWidget);
  });

  testWidgets('a busy form neither leaves nor asks', (tester) async {
    await _open(tester, dirty: true, busy: true);
    await _systemBack(tester);
    expect(find.text('form'), findsOneWidget);
    expect(find.text('Discard changes?'), findsNothing);
  });
}
