import 'package:flutter_bedrock/core/utils/typedefs.dart';
import 'package:flutter_bedrock/features/_template/domain/entities/example.dart';

/// The domain-facing contract for this feature. The presentation layer depends
/// only on this abstraction; the concrete implementation lives in `data/` and
/// is provided via DI. This keeps controllers testable (swap a fake repo) and
/// decoupled from networking/caching details.
abstract interface class ExampleRepository {
  /// Fetches all examples (offline-first: cache-then-network in the impl).
  FutureResult<List<Example>> getExamples();

  /// Fetches a single example by [id].
  FutureResult<Example> getExample(int id);
}
