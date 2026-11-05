import 'package:flutter/material.dart';
import 'package:flutter_bedrock/catalog/catalog_examples.dart';
import 'package:flutter_bedrock/catalog/catalog_registry.dart';
import 'package:flutter_bedrock/l10n/generated/app_localizations.dart';
import 'package:flutter_bedrock/shared/theme/app_theme.dart';
import 'package:flutter_bedrock/shared/theme/brand_config.dart';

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
    return MaterialApp(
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
            l.catalogAttachments,
            l.catalogApi,
          ];
          return Scaffold(
            appBar: AppBar(title: Text(l.catalogTitle)),
            body: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                DropdownButtonFormField<ThemeMode>(
                  initialValue: _mode,
                  decoration: InputDecoration(labelText: l.settingsTheme),
                  items: [
                    DropdownMenuItem(
                      value: ThemeMode.system,
                      child: Text(l.appearanceSystem),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.light,
                      child: Text(l.appearanceLight),
                    ),
                    DropdownMenuItem(
                      value: ThemeMode.dark,
                      child: Text(l.appearanceDark),
                    ),
                  ],
                  onChanged: (value) => setState(() => _mode = value!),
                ),
                DropdownButtonFormField<String>(
                  initialValue: _locale.languageCode,
                  decoration: InputDecoration(labelText: l.settingsLanguage),
                  items: [
                    DropdownMenuItem(
                      value: 'en',
                      child: Text(l.languageEnglish),
                    ),
                    DropdownMenuItem(value: 'ms', child: Text(l.languageMalay)),
                    DropdownMenuItem(
                      value: 'zh',
                      child: Text(l.languageChinese),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _locale = Locale(value!)),
                ),
                Text('${l.catalogRadius}: ${_radius.round()}'),
                Slider(
                  value: _radius,
                  max: 32,
                  onChanged: (v) => setState(() => _radius = v),
                ),
                Text('${l.catalogBorder}: ${_border.toStringAsFixed(1)}'),
                Slider(
                  value: _border,
                  max: 4,
                  onChanged: (v) => setState(() => _border = v),
                ),
                Text('${l.catalogDensity}: ${_density.toStringAsFixed(1)}'),
                Slider(
                  value: _density,
                  min: .8,
                  max: 1.5,
                  onChanged: (v) => setState(() => _density = v),
                ),
                Text('${l.catalogTextScale}: ${_scale.toStringAsFixed(1)}'),
                Slider(
                  value: _scale,
                  min: 1,
                  max: 2,
                  onChanged: (v) => setState(() => _scale = v),
                ),
                SwitchListTile(
                  title: Text(l.catalogRtl),
                  value: _rtl,
                  onChanged: (v) => setState(() => _rtl = v),
                ),
                SwitchListTile(
                  title: Text(l.catalogReducedMotion),
                  value: _reduced,
                  onChanged: (v) => setState(() => _reduced = v),
                ),
                for (final section in CatalogSection.values)
                  ListTile(
                    title: Text(titles[section.index]),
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
    );
  }
}
