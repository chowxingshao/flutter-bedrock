import 'package:flutter_bedrock/features/app_gate/domain/app_version.dart';
import 'package:flutter_bedrock/features/app_gate/domain/gate_state.dart';
import 'package:flutter_bedrock/features/app_gate/domain/version_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const v100 = AppVersion(1, 0, 0);
  const v110 = AppVersion(1, 1, 0);
  const v200 = AppVersion(2, 0, 0);
  final store = Uri.parse('https://example.com/store');
  final fallback = Uri.parse('market://details?id=com.example');

  VersionPolicy policy({
    AppVersion minimum = v100,
    AppVersion recommended = v100,
    bool maintenance = false,
    Uri? storeUrl,
  }) => VersionPolicy(
    minimum: minimum,
    recommended: recommended,
    maintenance: maintenance,
    storeUrl: storeUrl,
  );

  test('no policy is open', () {
    expect(evaluateGate(installed: v100), const GateOpen());
  });

  test('maintenance outranks everything, even an unknown version', () {
    expect(
      evaluateGate(policy: policy(maintenance: true, minimum: v200)),
      const GateMaintenance(),
    );
    expect(
      evaluateGate(
        policy: policy(maintenance: true, minimum: v200),
        installed: v100,
      ),
      const GateMaintenance(),
    );
  });

  test('an unknown installed version never blocks on version', () {
    expect(evaluateGate(policy: policy(minimum: v200)), const GateOpen());
  });

  test('below minimum is a force update', () {
    expect(
      evaluateGate(
        policy: policy(minimum: v200, recommended: v200, storeUrl: store),
        installed: v110,
      ),
      GateForceUpdate(store),
    );
  });

  test('below recommended is update available unless dismissed', () {
    final p = policy(recommended: v200, storeUrl: store);
    expect(
      evaluateGate(policy: p, installed: v110),
      GateUpdateAvailable(v200, store),
    );
    expect(
      evaluateGate(policy: p, installed: v110, dismissedRecommended: v200),
      const GateOpen(),
    );
    expect(
      evaluateGate(policy: p, installed: v110, dismissedRecommended: v110),
      GateUpdateAvailable(v200, store),
    );
  });

  test('current or newer is open', () {
    expect(
      evaluateGate(
        policy: policy(recommended: v110),
        installed: v110,
      ),
      const GateOpen(),
    );
    expect(
      evaluateGate(
        policy: policy(recommended: v110),
        installed: v200,
      ),
      const GateOpen(),
    );
  });

  test('recommended below minimum counts as minimum', () {
    expect(
      evaluateGate(
        policy: policy(minimum: v110),
        installed: v110,
      ),
      const GateOpen(),
    );
  });

  test('store link falls back to env and drops disallowed schemes', () {
    expect(
      evaluateGate(
        policy: policy(minimum: v200),
        installed: v100,
        fallbackStoreUrl: fallback,
      ),
      GateForceUpdate(fallback),
    );
    expect(
      evaluateGate(
        policy: policy(minimum: v200, storeUrl: Uri.parse('http://x.test')),
        installed: v100,
        fallbackStoreUrl: fallback,
      ),
      GateForceUpdate(fallback),
    );
    expect(
      evaluateGate(
        policy: policy(minimum: v200, storeUrl: Uri.parse('javascript:x')),
        installed: v100,
      ),
      const GateForceUpdate(null),
    );
  });

  test('only force update and maintenance block', () {
    expect(const GateOpen().blocking, isFalse);
    expect(const GateUpdateAvailable(v200, null).blocking, isFalse);
    expect(const GateForceUpdate(null).blocking, isTrue);
    expect(const GateMaintenance().blocking, isTrue);
  });
}
