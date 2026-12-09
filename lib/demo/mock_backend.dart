/// What `/app/version-policy` answers, chosen from Settings in mock mode.
enum GateScenario { normal, updateAvailable, forceUpdate, maintenance }

/// The demo API contract is intentionally separate from core infrastructure.
class MockResponse {
  const MockResponse(this.statusCode, [this.body]);
  final int statusCode;
  final Object? body;
}

class MockBackend {
  MockBackend({
    DateTime Function()? clock,
    this.requireAuth = false,
    this.accessTokenLifetime = const Duration(minutes: 2),
    this.refreshTokenLifetime = const Duration(days: 7),
  }) : _clock = clock ?? DateTime.now {
    reset();
  }
  final DateTime Function() _clock;
  final bool requireAuth;
  final Duration accessTokenLifetime;
  final Duration refreshTokenLifetime;
  final Map<String, Map<String, dynamic>> _items = {};
  int _nextId = 4;

  /// Dev action: the app gate state the demo simulates (lib/app/screens/settings_screen.dart).
  GateScenario gateScenario = GateScenario.normal;

  /// What `GET /app/config` answers before any change (the remote-config
  /// demo, docs/product-services.md).
  static const Map<String, Object> defaultRemoteConfig = {
    'items_create_enabled': true,
  };

  /// What `GET /app/config` answers; Settings' "Dev: remote config hides
  /// New item" switch edits it.
  final Map<String, Object> remoteConfig = {...defaultRemoteConfig};

  void resetRemoteConfig() => remoteConfig
    ..clear()
    ..addAll(defaultRemoteConfig);

  // Demo tokens are self-describing (`<account>.<a|r>.<issuedMillis>.<serial>`)
  // so a session stored on the device survives an app restart even though
  // this backend lives in memory. Never copy this into a real backend.
  // Used-refresh tracking and serial-based revocation below are per process:
  // they reset when the app restarts (demo only).
  int _serial = 0;
  int? _accessRevokedThrough;
  int? _refreshRevokedThrough;
  final Set<String> _usedRefreshTokens = {};

  /// Dev action: every access token issued so far stops working; refresh
  /// tokens still renew the session.
  void expireAccessTokens() => _accessRevokedThrough = _serial;

  /// Dev action: every token issued so far stops working.
  void expireAllSessions() {
    _accessRevokedThrough = _serial;
    _refreshRevokedThrough = _serial;
  }

  /// When a demo token stops being accepted by its lifetime alone (Dev
  /// revocations are not reflected); `null` for anything that is not a demo
  /// token. The debug drawer shows it; never the token.
  DateTime? tokenExpiresAt(String token) {
    final parts = token.split('.');
    if (parts.length != 4) return null;
    final lifetime = switch (parts[1]) {
      'a' => accessTokenLifetime,
      'r' => refreshTokenLifetime,
      _ => null,
    };
    final millis = int.tryParse(parts[2]);
    if (lifetime == null || millis == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(millis).add(lifetime);
  }

  Map<String, dynamic> _issue(String account) {
    final issued = _clock().millisecondsSinceEpoch;
    _serial++;
    return {
      'token': '$account.a.$issued.$_serial',
      'refreshToken': '$account.r.$issued.$_serial',
      'user': _user(account),
    };
  }

  ({String account, DateTime issued, int serial})? _parse(
    String? token,
    String kind,
  ) {
    final parts = token?.split('.');
    if (parts == null || parts.length != 4 || parts[1] != kind) return null;
    final millis = int.tryParse(parts[2]);
    final serial = int.tryParse(parts[3]);
    if (millis == null || serial == null || _user(parts[0]) == null) {
      return null;
    }
    return (
      account: parts[0],
      issued: DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true),
      serial: serial,
    );
  }

  bool _revoked(int serial, int? through) =>
      through != null && serial <= through;

  /// The account behind a live access token, or null.
  String? _accountFor(String? accessToken) {
    final parsed = _parse(accessToken, 'a');
    if (parsed == null) return null;
    if (_clock().difference(parsed.issued) >= accessTokenLifetime) return null;
    if (_revoked(parsed.serial, _accessRevokedThrough)) return null;
    return parsed.account;
  }

  Map<String, dynamic>? _user(String? account) => switch (account) {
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

  void reset() {
    gateScenario = GateScenario.normal;
    resetRemoteConfig();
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

  Map<String, dynamic> _policy(
    String minimum,
    String recommended, {
    bool maintenance = false,
  }) => {
    'minimumVersion': minimum,
    'recommendedVersion': recommended,
    'maintenance': maintenance,
  };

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
    // Public: answered before any auth check, so a dead token never blocks it.
    if (path == '/app/config' && method == 'GET') {
      return MockResponse(200, Map<String, Object>.of(remoteConfig));
    }
    if (path == '/app/version-policy' && method == 'GET') {
      return MockResponse(200, switch (gateScenario) {
        GateScenario.normal => _policy('0.0.0', '0.0.0'),
        GateScenario.updateAvailable => _policy('0.0.0', '999.0.0'),
        GateScenario.forceUpdate => _policy('999.0.0', '999.0.0'),
        GateScenario.maintenance => _policy(
          '0.0.0',
          '0.0.0',
          maintenance: true,
        ),
      });
    }
    final token = headers['Authorization']?.toString().replaceFirst(
      'Bearer ',
      '',
    );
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
      return MockResponse(200, _issue(selected));
    }
    if (path == '/auth/refresh' && method == 'POST') {
      final presented = body is Map<String, dynamic>
          ? body['refreshToken'] as String?
          : null;
      final parsed = _parse(presented, 'r');
      if (parsed == null ||
          _usedRefreshTokens.contains(presented) ||
          _clock().difference(parsed.issued) >= refreshTokenLifetime ||
          _revoked(parsed.serial, _refreshRevokedThrough)) {
        return _error(401, 'REFRESH_INVALID');
      }
      _usedRefreshTokens.add(presented!);
      return MockResponse(200, _issue(parsed.account));
    }
    final account = _accountFor(token);
    if (path == '/auth/me' && method == 'GET') {
      return account == null
          ? _error(401, 'SESSION_EXPIRED')
          : MockResponse(200, _user(account));
    }
    if (path == '/auth/logout' && method == 'POST') {
      return account == null
          ? _error(401, 'SESSION_EXPIRED')
          : const MockResponse(204);
    }
    if (requireAuth) {
      // A request that presents a dead token is refused even on a public
      // read, as real APIs do; one with no token stays public.
      if (token != null && token.isNotEmpty && account == null) {
        return _error(401, 'SESSION_EXPIRED');
      }
      if (method != 'GET') {
        if (account == null) return _error(401, 'UNAUTHORIZED');
        final roles = _user(account)!['roles']! as List<String>;
        if (!roles.contains('items.write')) return _error(403, 'FORBIDDEN');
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
