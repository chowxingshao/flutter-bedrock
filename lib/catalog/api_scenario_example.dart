import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bedrock/core/network/base_api.dart';
import 'package:flutter_bedrock/core/result/result.dart';
import 'package:flutter_bedrock/demo/mock_backend.dart';
import 'package:flutter_bedrock/demo/mock_dio_adapter.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_slider.dart';

class ApiScenarioExample extends StatefulWidget {
  const ApiScenarioExample({super.key});
  @override
  State<ApiScenarioExample> createState() => _ApiScenarioExampleState();
}

class _ApiScenarioExampleState extends State<ApiScenarioExample> {
  final _adapter = MockDioAdapter(MockBackend());
  late final Dio _dio = Dio(
    BaseOptions(baseUrl: 'https://mock.bedrock.invalid'),
  )..httpClientAdapter = _adapter;
  bool _loading = false;
  bool? _success;
  int _total = 0;
  @override
  void dispose() {
    _dio.close(force: true);
    super.dispose();
  }

  Future<void> _request() async {
    setState(() {
      _loading = true;
      _success = null;
    });
    final result = await BaseApi(
      _dio,
    ).get('/items', parser: (json) => json['total']! as int);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _success = result.isSuccess;
      _total = result.valueOrNull ?? 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppDropdownField<MockScenario>(
          value: _adapter.scenario,
          items: [
            for (final scenario in MockScenario.values)
              AppDropdownItem(value: scenario, label: scenario.name),
          ],
          onChanged: _loading
              ? null
              : (value) => setState(() => _adapter.scenario = value!),
        ),
        Text(l.catalogDelay),
        AppSlider(
          value: _adapter.latency.inMilliseconds.toDouble(),
          max: 2000,
          onChanged: _loading
              ? null
              : (value) => setState(
                  () =>
                      _adapter.latency = Duration(milliseconds: value.round()),
                ),
        ),
        AppButton(
          label: l.itemsRetry,
          isLoading: _loading,
          onPressed: _request,
        ),
        if (_success != null)
          Text(_success! ? '${l.itemsTitle}: $_total' : l.itemsError),
      ],
    );
  }
}
