import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_pressable/app_pressable.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/messaging/emoji_data.dart';
import 'package:flutter/material.dart';

/// The emoji picker body — search + category tabs + grid — with no sheet chrome
/// so it can be embedded inline or inside a bottom sheet (e.g. the shared
/// [AppMessageComposer]'s emoji/GIF sheet). Give it a bounded height (it uses an
/// [Expanded] grid). [onSelect] fires for each tap so the host can insert the
/// emoji at the composer's caret and keep the sheet open for several picks.
class EmojiPickerPanel extends StatefulWidget {
  const EmojiPickerPanel({required this.onSelect, super.key});

  final ValueChanged<String> onSelect;

  @override
  State<EmojiPickerPanel> createState() => _EmojiPickerPanelState();
}

class _EmojiPickerPanelState extends State<EmojiPickerPanel> {
  final _search = TextEditingController();
  String _query = '';

  // No resource token covers an emoji glyph's font size — named locally.
  static const double _tabGlyphSize = 20;
  static const double _gridGlyphSize = 24;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<String> get _results {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final seen = <String>{};
    final hits = <String>[];
    for (final cat in emojiCategories) {
      for (final (char, name) in cat.items) {
        if (name.contains(q) && seen.add(char)) hits.add(char);
      }
    }
    return hits;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final searching = _query.trim().isNotEmpty;

    return DefaultTabController(
      length: emojiCategories.length,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppTextField(
            controller: _search,
            hint: l10n.chatEmojiSearchHint,
            onChanged: (v) => setState(() => _query = v),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (!searching)
            TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.center,
              tabs: [
                for (final cat in emojiCategories)
                  Tab(
                    child: Text(
                      cat.tab,
                      style: const TextStyle(fontSize: _tabGlyphSize),
                    ),
                  ),
              ],
            ),
          Expanded(
            child: searching
                ? _EmojiGrid(
                    emojis: _results,
                    glyphSize: _gridGlyphSize,
                    onSelect: widget.onSelect,
                  )
                : TabBarView(
                    children: [
                      for (final cat in emojiCategories)
                        _EmojiGrid(
                          emojis: [for (final e in cat.items) e.$1],
                          glyphSize: _gridGlyphSize,
                          onSelect: widget.onSelect,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

/// A scrollable grid of tappable emoji.
class _EmojiGrid extends StatelessWidget {
  const _EmojiGrid({
    required this.emojis,
    required this.glyphSize,
    required this.onSelect,
  });

  final List<String> emojis;
  final double glyphSize;
  final ValueChanged<String> onSelect;

  // No resource token covers an emoji grid's column count — named locally.
  static const int _crossAxisCount = 8;

  @override
  Widget build(BuildContext context) {
    if (emojis.isEmpty) {
      return Center(
        child: Text(
          context.l10n.chatEmojiEmpty,
          style: context.appText.bodyMedium.copyWith(
            color: context.appColors.textSecondary,
          ),
        ),
      );
    }
    return GridView.builder(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _crossAxisCount,
      ),
      itemCount: emojis.length,
      itemBuilder: (context, index) {
        final emoji = emojis[index];
        return AppPressable.ink(
          intensity: AppPressIntensity.strong,
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: () => onSelect(emoji),
          child: Center(
            child: Text(emoji, style: TextStyle(fontSize: glyphSize)),
          ),
        );
      },
    );
  }
}
