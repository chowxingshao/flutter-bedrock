import 'package:flutter/material.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';
import 'package:flutter_bedrock/shared/theme/resources/app_dimens.dart';
import 'package:flutter_bedrock/shared/widgets/app_button/app_button.dart';
import 'package:flutter_bedrock/shared/widgets/app_choice_chips/app_choice_chips.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icon.dart';
import 'package:flutter_bedrock/shared/widgets/app_icon/app_icons.dart';
import 'package:flutter_bedrock/shared/widgets/forms/app_text_field.dart';
import 'package:flutter_bedrock/shared/widgets/messaging/emoji_picker_panel.dart';

/// Builds the GIF tab body for [AppMessageComposer]'s picker panel. The composer
/// stays decoupled from any feature's GIF backend: the caller (e.g. chat)
/// supplies its own GIF panel here, wired to call [onSelect] with the chosen
/// GIF's URL. [onSelect] already closes the panel, so the panel needn't.
typedef GifPanelBuilder =
    Widget Function(BuildContext context, ValueChanged<String> onSelect);

/// A reusable message composer: an [AppTextField] with a **leading emoji button**
/// (prefix) and an **optional attachment button** (suffix), with the **send**
/// button ([AppButton]) beside the field. Tapping the emoji button opens an
/// **inline panel below the field** — never covering it —
/// that replaces the keyboard (WhatsApp-style): the field stays visible and you
/// keep typing while the panel is up. The panel hosts the emoji grid and, when
/// [showGif] is set, a **GIF** tab switched with an [AppChoiceChips] on top.
///
/// Shared across features (the notes reply field, the chat composer). The caller
/// owns the [controller] (prefill / clear) and the send / attachment / GIF
/// actions; this widget lays out the field and drives the emoji/GIF panel.
/// Toggle features with [showAttachment] / [showGif]. GIF stays feature-agnostic:
/// pass [gifPanelBuilder] to supply the tab body and [onGifSelected] for the pick.
class AppMessageComposer extends StatefulWidget {
  const AppMessageComposer({
    required this.controller,
    required this.onSend,
    this.focusNode,
    this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.isSending = false,
    this.enabled = true,
    this.minLines = 1,
    this.maxLines = 5,
    this.showAttachment = false,
    this.onAttach,
    this.showGif = false,
    this.gifPanelBuilder,
    this.onGifSelected,
    super.key,
  }) : assert(
         !showGif || gifPanelBuilder != null,
         'showGif requires a gifPanelBuilder to supply the GIF tab body.',
       );

  /// The text being composed. Owned by the caller (prefill / clear on send).
  final TextEditingController controller;

  /// Fired when the send button (or the keyboard send action) is triggered. The
  /// caller reads [controller] / its own attachment state and decides what to do
  /// (a no-op when there's nothing to send is the caller's responsibility).
  final VoidCallback onSend;

  /// Optional external focus node (e.g. so the caller can focus on reply/edit).
  final FocusNode? focusNode;
  final String? hintText;
  final ValueChanged<String>? onChanged;

  /// When set, the keyboard shows a send action that calls this (single-line
  /// composers like the notes reply); leave null for a multi-line composer whose
  /// enter key inserts a newline (chat).
  final VoidCallback? onSubmitted;

  /// Disables the controls and shows a spinner on send.
  final bool isSending;
  final bool enabled;
  final int minLines;
  final int maxLines;

  /// Shows the trailing attachment button, wired to [onAttach].
  final bool showAttachment;
  final VoidCallback? onAttach;

  /// Adds a GIF tab to the inline panel (segmented Emoji | GIF). Requires
  /// [gifPanelBuilder]; picks are delivered to [onGifSelected].
  final bool showGif;
  final GifPanelBuilder? gifPanelBuilder;
  final ValueChanged<String>? onGifSelected;

  @override
  State<AppMessageComposer> createState() => _AppMessageComposerState();
}

/// The two tabs of the inline picker panel.
enum _PickerTab { emoji, gif }

class _AppMessageComposerState extends State<AppMessageComposer> {
  FocusNode? _internalFocus;
  FocusNode get _focus => widget.focusNode ?? (_internalFocus ??= FocusNode());

  /// Whether the inline emoji/GIF panel is showing in place of the keyboard.
  bool _panelOpen = false;
  _PickerTab _tab = _PickerTab.emoji;

  /// Last observed soft-keyboard height, reused to size the inline panel so
  /// swapping keyboard ↔ panel doesn't jump (WhatsApp-style).
  double _lastKeyboardHeight = _defaultPanelHeight;

  // No resource token covers the emoji/GIF panel's height defaults — named
  // locally.
  static const double _defaultPanelHeight = 300;
  static const double _minPanelHeight = 200;
  static const double _maxPanelHeight = 360;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(AppMessageComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Re-bind the focus listener if the caller swapped the focus node.
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChange);
      widget.focusNode?.addListener(_onFocusChange);
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _internalFocus?.dispose();
    super.dispose();
  }

  /// Focusing the field (which raises the keyboard) closes the inline panel.
  void _onFocusChange() {
    if (_focus.hasFocus && _panelOpen) setState(() => _panelOpen = false);
  }

  /// Toggles the panel: opening it dismisses the keyboard; the emoji button
  /// again (now a keyboard glyph) closes it and brings the keyboard back.
  void _togglePanel() {
    if (_panelOpen) {
      setState(() => _panelOpen = false);
      _focus.requestFocus();
    } else {
      _focus.unfocus();
      setState(() => _panelOpen = true);
    }
  }

  /// Inserts [emoji] at the caret (replacing any selection) and keeps the caret
  /// after the glyph, so the panel stays open for several taps.
  void _insertEmoji(String emoji) {
    final value = widget.controller.value;
    final sel = value.selection;
    final start = sel.start < 0 ? value.text.length : sel.start;
    final end = sel.end < 0 ? value.text.length : sel.end;
    widget.controller.value = value.copyWith(
      text: value.text.replaceRange(start, end, emoji),
      selection: TextSelection.collapsed(offset: start + emoji.length),
      composing: TextRange.empty,
    );
  }

  void _onGifSelected(String url) {
    setState(() => _panelOpen = false);
    widget.onGifSelected?.call(url);
  }

  bool get _canInteract => widget.enabled && !widget.isSending;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    // Remember the keyboard height while it's up so the panel takes its place.
    final kbInset = MediaQuery.viewInsetsOf(context).bottom;
    if (kbInset > 80) _lastKeyboardHeight = kbInset;

    return PopScope(
      // While the panel is open, Back closes it instead of leaving the screen.
      canPop: !_panelOpen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _panelOpen = false);
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Field (emoji leading, attachment trailing) with the send button
          // beside it. Bottom-aligned so send stays put as the field grows.
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: AppTextField(
                  controller: widget.controller,
                  focusNode: _focus,
                  enabled: widget.enabled,
                  hint: widget.hintText,
                  minLines: widget.minLines,
                  maxLines: widget.maxLines,
                  textCapitalization: TextCapitalization.sentences,
                  textInputAction: widget.onSubmitted != null
                      ? TextInputAction.send
                      : null,
                  onChanged: widget.onChanged,
                  onSubmitted: widget.onSubmitted == null
                      ? null
                      : (_) => widget.onSubmitted!(),
                  // Both prefix/suffix here are raw IconButtons, not
                  // AppIconButton: AppTextField's prefixIcon/suffixIcon slot
                  // needs this tight, zero-constraint sizing to sit inline with
                  // the text — AppIconButton's fixed 32/40/48 box wouldn't fit.
                  prefixIcon: IconButton(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints(),
                    onPressed: _canInteract ? _togglePanel : null,
                    color: colors.textSecondary,
                    tooltip: context.l10n.chatEmojiTooltip,
                    icon: AppIcon(
                      _panelOpen ? AppIcons.keyboard : AppIcons.emoji,
                    ),
                  ),
                  suffixIcon: widget.showAttachment
                      ? IconButton(
                          onPressed: _canInteract ? widget.onAttach : null,
                          icon: const AppIcon(
                            AppIcons.attachment,
                          ),
                          color: colors.textSecondary,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              // Send lives outside the field. AppButton owns the filled look and
              // the spinner while sending (isLoading also disables it).
              AppButton(
                icon: AppIcons.send,
                onPressed: _canInteract ? widget.onSend : null,
                isLoading: widget.isSending,
                fullWidth: false,
              ),
            ],
          ),
          if (_panelOpen)
            _InlinePanel(
              height:
                  (_lastKeyboardHeight -
                          MediaQuery.viewPaddingOf(context).bottom)
                      .clamp(_minPanelHeight, _maxPanelHeight),
              tab: _tab,
              onTab: (t) => setState(() => _tab = t),
              onEmoji: _insertEmoji,
              gifPanelBuilder: widget.showGif ? widget.gifPanelBuilder : null,
              onGifSelected: _onGifSelected,
            ),
        ],
      ),
    );
  }
}

/// The inline panel shown under the field in place of the keyboard: an optional
/// segmented Emoji | GIF switch over the currently selected panel. Only the
/// active panel is built (not both) — offstage scrollables here trip Flutter's
/// `parentDataDirty` semantics assertion. With no [gifPanelBuilder] it's just
/// emoji.
class _InlinePanel extends StatelessWidget {
  const _InlinePanel({
    required this.height,
    required this.tab,
    required this.onTab,
    required this.onEmoji,
    required this.onGifSelected,
    this.gifPanelBuilder,
  });

  final double height;
  final _PickerTab tab;
  final ValueChanged<_PickerTab> onTab;
  final ValueChanged<String> onEmoji;
  final ValueChanged<String> onGifSelected;
  final GifPanelBuilder? gifPanelBuilder;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final l10n = context.l10n;
    final gifBuilder = gifPanelBuilder;

    Widget emoji() => EmojiPickerPanel(onSelect: onEmoji);

    final Widget body;
    if (gifBuilder == null) {
      body = emoji();
    } else {
      body = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppChoiceChips<_PickerTab>(
            selected: tab,
            onSelected: onTab,
            options: [
              AppChoice(value: _PickerTab.emoji, label: l10n.chatEmojiTooltip),
              AppChoice(value: _PickerTab.gif, label: l10n.chatGifTooltip),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          // Build only the active panel — see the class doc (parentDataDirty).
          Expanded(
            child: tab == _PickerTab.emoji
                ? emoji()
                : gifBuilder(context, onGifSelected),
          ),
        ],
      );
    }

    return SizedBox(
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.border)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.sm,
            AppSpacing.sm,
            AppSpacing.sm,
            0,
          ),
          child: body,
        ),
      ),
    );
  }
}
