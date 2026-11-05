import 'package:flutter_bedrock/core/result/result.dart';

/// JSON object shape used throughout the data layer.
typedef Json = Map<String, dynamic>;

/// Converts a decoded JSON object into a model of type [T].
typedef JsonParser<T> = T Function(Json json);

/// Shorthand for an async operation returning a [Result].
typedef FutureResult<T> = Future<Result<T>>;
