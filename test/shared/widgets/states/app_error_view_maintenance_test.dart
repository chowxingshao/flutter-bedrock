import 'package:flutter_bedrock/core/error/app_exception.dart';
import 'package:flutter_bedrock/shared/widgets/states/app_error_view.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/pump_app.dart';

void main() {
  testWidgets('a 503 shows localized maintenance text', (tester) async {
    await pumpApp(
      tester,
      const AppErrorView(
        exception: MaintenanceException('English text from the mapper'),
      ),
    );
    expect(find.text('Under maintenance'), findsOneWidget);
    expect(
      find.text('The service is updating. Please try again in a moment.'),
      findsOneWidget,
    );
    expect(find.text('English text from the mapper'), findsNothing);
  });

  testWidgets('an explicit title and message still win', (tester) async {
    await pumpApp(
      tester,
      const AppErrorView(
        exception: MaintenanceException('x'),
        title: 'Custom title',
        message: 'Custom message',
      ),
    );
    expect(find.text('Custom title'), findsOneWidget);
    expect(find.text('Custom message'), findsOneWidget);
  });

  testWidgets('other exceptions keep their message', (tester) async {
    await pumpApp(
      tester,
      const AppErrorView(exception: NetworkException('No connection')),
    );
    expect(find.text('Something went wrong'), findsOneWidget);
    expect(find.text('No connection'), findsOneWidget);
  });

  testWidgets('a pin failure shows localized insecure-connection text', (
    tester,
  ) async {
    await pumpApp(
      tester,
      const AppErrorView(exception: CertificatePinningException('english')),
    );
    expect(
      find.text(
        "Can't connect securely. If you're on public or work Wi-Fi, try "
        'another network.',
      ),
      findsOneWidget,
    );
    expect(find.text('english'), findsNothing);
  });
}
