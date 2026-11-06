import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/items/domain/item.dart';
import 'package:flutter_bedrock/features/items/presentation/controllers/items_controller.dart';
import 'package:flutter_bedrock/features/items/presentation/screens/item_form_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../support/pump_app.dart';

class RejectingRepository implements ItemRepository {
  @override
  FutureResult<Item> create(ItemDraft draft) async => const Failure(
    ValidationException(
      'Invalid',
      errors: {
        'name': ['BLOCKED'],
      },
    ),
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('server field errors are localized and preserve entered values', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const ItemFormScreen(),
      overrides: [
        itemsRepositoryProvider.overrideWithValue(RejectingRepository()),
      ],
    );
    await tester.enterText(find.byType(TextFormField).first, 'Entered name');
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(
      find.text('The server could not accept this value.'),
      findsOneWidget,
    );
    expect(find.text('Entered name'), findsOneWidget);
    expect(find.text('BLOCKED'), findsNothing);
  });
}
