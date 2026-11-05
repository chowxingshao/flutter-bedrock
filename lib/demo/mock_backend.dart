/// The demo API contract is intentionally separate from core infrastructure.
class MockResponse {
  const MockResponse(this.statusCode, [this.body]);
  final int statusCode;
  final Object? body;
}

class MockBackend {
  MockBackend({DateTime Function()? clock, this.requireAuth = false})
    : _clock = clock ?? DateTime.now {
    reset();
  }
  final DateTime Function() _clock;
  final bool requireAuth;
  final Map<String, Map<String, dynamic>> _items = {};
  int _nextId = 4;
  void reset() {
    _nextId = 4;
    _items.clear();
    for (final entry in ['Desk lamp', 'Notebook', 'Travel mug'].indexed) {
      final id = '${entry.$1 + 1}';
      _items[id] = {
        'id': id,
        'name': entry.$2,
        'description': '',
        'status': 'active',
        'createdAt': '2026-01-01T00:00:00.000Z',
        'updatedAt': '2026-01-01T00:00:00.000Z',
      };
    }
  }

  MockResponse _error(int status, String code, {Map<String, String>? fields}) =>
      MockResponse(status, {
        'code': code,
        'message': code,
        if (fields != null) 'details': {'fields': fields},
      });

  Future<MockResponse> handle({
    required String method,
    required String path,
    Map<String, dynamic> query = const {},
    Object? body,
    Map<String, dynamic> headers = const {},
  }) async {
    final token = headers['Authorization']?.toString().replaceFirst(
      'Bearer ',
      '',
    );
    Map<String, dynamic>? user(String? token) => switch (token) {
      'demo-admin' => {
        'id': 'admin',
        'displayName': 'Demo Admin',
        'email': 'admin@example.com',
        'roles': ['items.read', 'items.write'],
      },
      'demo-viewer' => {
        'id': 'viewer',
        'displayName': 'Demo Viewer',
        'email': 'viewer@example.com',
        'roles': ['items.read'],
      },
      _ => null,
    };
    if (path == '/auth/login' && method == 'POST') {
      if (body is! Map<String, dynamic> || body['password'] != 'demo1234') {
        return _error(401, 'INVALID_CREDENTIALS');
      }
      final selected = switch (body['email']) {
        'admin@example.com' => 'demo-admin',
        'viewer@example.com' => 'demo-viewer',
        _ => null,
      };
      if (selected == null) return _error(401, 'INVALID_CREDENTIALS');
      return MockResponse(200, {'token': selected, 'user': user(selected)});
    }
    if (path == '/auth/me' && method == 'GET') {
      final identity = user(token);
      return identity == null
          ? _error(401, 'SESSION_EXPIRED')
          : MockResponse(200, identity);
    }
    if (path == '/auth/logout' && method == 'POST') {
      return const MockResponse(204);
    }
    if (requireAuth && method != 'GET') {
      final identity = user(token);
      if (identity == null) return _error(401, 'UNAUTHORIZED');
      if (!(identity['roles']! as List<String>).contains('items.write')) {
        return _error(403, 'FORBIDDEN');
      }
    }
    final parts = Uri.parse(
      path,
    ).path.split('/').where((part) => part.isNotEmpty).toList();
    if (parts.isEmpty || parts.first != 'items' || parts.length > 2) {
      return _error(404, 'NOT_FOUND');
    }
    final id = parts.length == 2 ? parts[1] : null;
    if (id != null && !_items.containsKey(id)) return _error(404, 'NOT_FOUND');
    if (method == 'GET' && id == null) {
      final page = int.tryParse('${query['page'] ?? 1}');
      final size = int.tryParse('${query['pageSize'] ?? 20}');
      if (page == null || page < 1 || size == null || size < 1 || size > 100) {
        return _error(422, 'INVALID_PAGE');
      }
      final search = '${query['search'] ?? ''}'.trim().toLowerCase();
      final status = query['status'];
      if (status != null && !['active', 'archived'].contains(status)) {
        return _error(422, 'INVALID_STATUS');
      }
      final matching =
          _items.values
              .where(
                (item) =>
                    (item['name']! as String).toLowerCase().contains(search) &&
                    (status == null || item['status'] == status),
              )
              .toList()
            ..sort((a, b) {
              final date = (a['createdAt']! as String).compareTo(
                b['createdAt']! as String,
              );
              return date != 0
                  ? date
                  : (a['id']! as String).compareTo(b['id']! as String);
            });
      return MockResponse(200, {
        'items': matching
            .skip((page - 1) * size)
            .take(size)
            .map(Map<String, dynamic>.from)
            .toList(),
        'total': matching.length,
        'page': page,
        'pageSize': size,
      });
    }
    if (method == 'GET' && id != null) {
      return MockResponse(200, Map<String, dynamic>.from(_items[id]!));
    }
    if (method == 'DELETE' && id != null) {
      _items.remove(id);
      return const MockResponse(204);
    }
    if ((method == 'POST' && id == null) || (method == 'PUT' && id != null)) {
      if (body is! Map<String, dynamic>) return _error(422, 'VALIDATION_ERROR');
      final name = body['name'];
      final description = body['description'] ?? '';
      final status = body['status'] ?? 'active';
      final fields = <String, String>{};
      if (name is! String || name.trim().isEmpty || name.trim().length > 120) {
        fields['name'] = 'INVALID_NAME';
      }
      if (description is! String || description.length > 2000) {
        fields['description'] = 'INVALID_DESCRIPTION';
      }
      if (!['active', 'archived'].contains(status)) {
        fields['status'] = 'INVALID_STATUS';
      }
      if (fields.isNotEmpty) {
        return _error(422, 'VALIDATION_ERROR', fields: fields);
      }
      final normalized = (name! as String).trim();
      if (_items.values.any(
        (item) =>
            item['id'] != id &&
            (item['name']! as String).toLowerCase() == normalized.toLowerCase(),
      )) {
        return _error(409, 'ITEM_EXISTS');
      }
      final key = id ?? '${_nextId++}';
      final now = _clock().toUtc().toIso8601String();
      final item = <String, dynamic>{
        'id': key,
        'name': normalized,
        'description': description,
        'status': status,
        'createdAt': _items[key]?['createdAt'] ?? now,
        'updatedAt': now,
      };
      _items[key] = item;
      return MockResponse(
        id == null ? 201 : 200,
        Map<String, dynamic>.from(item),
      );
    }
    return _error(405, 'METHOD_NOT_ALLOWED');
  }
}
