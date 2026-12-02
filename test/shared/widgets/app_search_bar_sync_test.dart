import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/widgets/app_search/app_search_bar.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/pump_app.dart';

void main() {
  late StateSetter setOuter;
  var value = 'one';

  Future<void> pumpBar(WidgetTester tester) => pumpApp(
    tester,
    Scaffold(
      body: StatefulBuilder(
        builder: (context, setState) {
          setOuter = setState;
          return AppSearchBar(
            hintText: 'Search',
            initialValue: value,
            onChanged: (_) {},
          );
        },
      ),
    ),
  );

  setUp(() => value = 'one');

  testWidgets('follows a new initialValue when nothing is being typed', (
    tester,
  ) async {
    await pumpBar(tester);
    setOuter(() => value = 'two');
    await tester.pump();
    expect(find.text('two'), findsOneWidget);
  });

  testWidgets('keeps what the user is typing', (tester) async {
    await pumpBar(tester);
    await tester.enterText(find.byType(TextField), 'typed');
    setOuter(() => value = 'two');
    await tester.pump();
    expect(find.text('typed'), findsOneWidget);
    // Let the pending debounce fire before the test ends.
    await tester.pump(const Duration(milliseconds: 400));
  });
}
