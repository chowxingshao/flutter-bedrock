import 'package:flutter_bedrock/core/remote_config/config_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('keys are equal by name', () {
    expect(
      const ConfigKey<bool>('a', true),
      const ConfigKey<bool>('a', false),
    );
    expect(
      const ConfigKey<bool>('a', true).hashCode,
      const ConfigKey<bool>('a', false).hashCode,
    );
    expect(
      const ConfigKey<bool>('a', true),
      isNot(const ConfigKey<bool>('b', true)),
    );
  });

  test('cast accepts its own type and ints for doubles only', () {
    const flag = ConfigKey<bool>('flag', false);
    const ratio = ConfigKey<double>('ratio', 0.5);
    const size = ConfigKey<int>('size', 10);
    const label = ConfigKey<String>('label', '');
    expect(flag.cast(true), isTrue);
    expect(flag.cast('true'), isNull);
    expect(ratio.cast(2), 2.0);
    expect(ratio.cast(0.25), 0.25);
    expect(size.cast(2.0), isNull);
    expect(label.cast(3), isNull);
    expect(label.cast(null), isNull);
  });

  test('cast uses the runtime type even through ConfigKey<Object>', () {
    const ConfigKey<Object> erased = ConfigKey<bool>('flag', false);
    expect(erased.cast('yes'), isNull);
    expect(erased.cast(true), isTrue);
  });

  test('names follow the snake_case rule', () {
    expect(ConfigKey.isValidName('items_create_enabled'), isTrue);
    expect(ConfigKey.isValidName('Items'), isFalse);
    expect(ConfigKey.isValidName('items-create'), isFalse);
    expect(ConfigKey.isValidName('x${'1' * 64}'), isFalse);
  });
}
