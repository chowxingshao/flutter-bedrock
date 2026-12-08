import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('CRUD roundtrip and reset stay in memory', () async {
    final backend = MockBackend();
    final created = await backend.handle(
      method: 'POST',
      path: '/items',
      body: {'name': 'Test item'},
    );
    expect(created.statusCode, 201);
    final id = (created.body! as Map<String, dynamic>)['id']! as String;
    expect(
      (await backend.handle(method: 'GET', path: '/items/$id')).statusCode,
      200,
    );
    final edited = await backend.handle(
      method: 'PUT',
      path: '/items/$id',
      body: {'name': 'Changed', 'status': 'archived'},
    );
    expect((edited.body! as Map<String, dynamic>)['name'], 'Changed');
    expect(
      (await backend.handle(method: 'DELETE', path: '/items/$id')).statusCode,
      204,
    );
    expect(
      (await backend.handle(method: 'GET', path: '/items/$id')).statusCode,
      404,
    );
    backend.reset();
    final list = await backend.handle(method: 'GET', path: '/items');
    expect((list.body! as Map<String, dynamic>)['total'], 3);
  });
  test('pagination validates bounds and search filters the total', () async {
    final backend = MockBackend();
    expect(
      (await backend.handle(
        method: 'GET',
        path: '/items',
        query: {'page': '0'},
      )).statusCode,
      422,
    );
    final response = await backend.handle(
      method: 'GET',
      path: '/items',
      query: {'search': 'not present'},
    );
    expect((response.body! as Map<String, dynamic>)['total'], 0);
  });
  test('invalid fields and duplicate names return explicit errors', () async {
    final backend = MockBackend();
    expect(
      (await backend.handle(
        method: 'POST',
        path: '/items',
        body: {'name': ' '},
      )).statusCode,
      422,
    );
    expect(
      (await backend.handle(
        method: 'POST',
        path: '/items',
        body: {'name': 'Desk lamp'},
      )).statusCode,
      409,
    );
    expect(
      (await backend.handle(method: 'GET', path: '/unknown')).statusCode,
      404,
    );
  });

  test('serves the version policy for the chosen gate scenario', () async {
    final backend = MockBackend();
    var response = await backend.handle(
      method: 'GET',
      path: '/app/version-policy',
    );
    expect(response.statusCode, 200);
    expect(response.body, {
      'minimumVersion': '0.0.0',
      'recommendedVersion': '0.0.0',
      'maintenance': false,
    });
    backend.gateScenario = GateScenario.maintenance;
    response = await backend.handle(method: 'GET', path: '/app/version-policy');
    expect((response.body! as Map)['maintenance'], isTrue);
    backend.reset();
    expect(backend.gateScenario, GateScenario.normal);
  });

  test('serves remote config publicly and resets it', () async {
    final backend = MockBackend(requireAuth: true);
    final response = await backend.handle(method: 'GET', path: '/app/config');
    expect(response.statusCode, 200);
    expect(response.body, MockBackend.defaultRemoteConfig);

    backend.remoteConfig['items_create_enabled'] = false;
    backend.reset();
    expect(backend.remoteConfig, MockBackend.defaultRemoteConfig);
  });
}
