# Localization

All user-facing copy lives in lib/l10n/app_en.arb, app_ms.arb and app_zh.arb. Run flutter gen-l10n after edits. Use context.l10n in app widgets and localization delegates in isolated tests/catalog. ARB metadata describes placeholders; never concatenate translated sentences.

LocaleController persists an explicit locale or follows the device. Keep its supportedLocales list, ARB files, app delegates and settings/catalog options aligned when adding/removing languages. Update tests that use a removed language. English is the fallback when the device language is unsupported.

Use intl DateFormat/NumberFormat with the resolved locale; choose currency from product configuration, not the language alone. Native Material labels come from Flutter localization delegates. Test RTL direction without claiming an untranslated language is supported. Test long labels, validation and text scale 2 with a keyboard open.
