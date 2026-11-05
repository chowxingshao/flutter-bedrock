import 'package:bedrock_api/bedrock_api.dart';
import 'package:dio/dio.dart';
import 'package:flutter_bedrock/core/di/injector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final generatedApiProvider = Provider<BedrockApi>(
  (ref) => BedrockApi(dio: getIt<Dio>(), interceptors: []),
);
