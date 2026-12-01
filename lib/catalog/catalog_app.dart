import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_examples.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/brand_config.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_spacing.dart';
import 'package:flutter_bedrock/shared/widgets/app_list_tile/app_list_tile.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_dropdown_field.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_slider.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_switch.dart';
import 'package:flutter_bedrock/shared/widgets/layouts/app_scaffold/app_scaffold.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Standalone mobile playground. It never boots app integrations or networking.
class CatalogApp extends StatefulWidget {
  const CatalogApp({super.key});
  @override
  State<CatalogApp> createState() => _CatalogState();
}

class _CatalogState extends State<CatalogApp> {
  ThemeMode _mode = ThemeMode.system;
  Locale _locale = const Locale('en');
  double _radius = 12;
  double _border = 1;
  double _density = 1;
  double _scale = 1;
  bool _rtl = false;
  bool _reduced = false;
  @override
  Widget build(BuildContext context) {
    final brand = BrandConfig(
      radius: _radius,
      borderWidth: _border,
      density: _density,
    );
    return ProviderScope(
      child: MaterialApp(
        theme: AppTheme.forBrightness(Brightness.light, brand: brand),
        darkTheme: AppTheme.forBrightness(Brightness.dark, brand: brand),
        themeMode: _mode,
        locale: _locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => Directionality(
          textDirection: _rtl ? TextDirection.rtl : TextDirection.ltr,
          child: MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(_scale),
              disableAnimations: _reduced,
            ),
            child: child!,
          ),
        ),
        home: Builder(
          builder: (context) {
            final l = AppLocalizations.of(context);
            final titles = [
              l.catalogActions,
              l.catalogInputs,
              l.catalogSelection,
              l.catalogSurfaces,
              l.catalogNavigation,
              l.catalogOverlays,
              l.catalogFeedback,
              l.catalogLists,
              l.catalogMotion,
              l.catalogApi,
            ];
            return AppScaffold(
              title: l.catalogTitle,
              padding: EdgeInsets.zero,
              body: ListView(
                padding: const EdgeInsets.all(AppSpacing.md),
                children: [
                  AppDropdownField<ThemeMode>(
                    value: _mode,
                    label: l.settingsTheme,
                    items: [
                      AppDropdownItem(
                        value: ThemeMode.system,
                        label: l.appearanceSystem,
                      ),
                      AppDropdownItem(
                        value: ThemeMode.light,
                        label: l.appearanceLight,
                      ),
                      AppDropdownItem(
                        value: ThemeMode.dark,
                        label: l.appearanceDark,
                      ),
                    ],
                    onChanged: (value) => setState(() => _mode = value!),
                  ),
                  AppDropdownField<String>(
                    value: _locale.languageCode,
                    label: l.settingsLanguage,
                    items: [
                      AppDropdownItem(value: 'en', label: l.languageEnglish),
                      AppDropdownItem(value: 'ms', label: l.languageMalay),
                      AppDropdownItem(value: 'zh', label: l.languageChinese),
                    ],
                    onChanged: (value) =>
                        setState(() => _locale = Locale(value!)),
                  ),
                  Text('${l.catalogRadius}: ${_radius.round()}'),
                  AppSlider(
                    value: _radius,
                    max: 32,
                    onChanged: (v) => setState(() => _radius = v),
                  ),
                  Text('${l.catalogBorder}: ${_border.toStringAsFixed(1)}'),
                  AppSlider(
                    value: _border,
                    max: 4,
                    onChanged: (v) => setState(() => _border = v),
                  ),
                  Text('${l.catalogDensity}: ${_density.toStringAsFixed(1)}'),
                  AppSlider(
                    value: _density,
                    min: .8,
                    max: 1.5,
                    onChanged: (v) => setState(() => _density = v),
                  ),
                  Text('${l.catalogTextScale}: ${_scale.toStringAsFixed(1)}'),
                  AppSlider(
                    value: _scale,
                    min: 1,
                    max: 2,
                    onChanged: (v) => setState(() => _scale = v),
                  ),
                  AppSwitch(
                    label: l.catalogRtl,
                    value: _rtl,
                    onChanged: (v) => setState(() => _rtl = v),
                  ),
                  AppSwitch(
                    label: l.catalogReducedMotion,
                    value: _reduced,
                    onChanged: (v) => setState(() => _reduced = v),
                  ),
                  for (final section in CatalogSection.values)
                    AppListTile(
                      title: titles[section.index],
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => CatalogExamples(
                            section: section,
                            title: titles[section.index],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
