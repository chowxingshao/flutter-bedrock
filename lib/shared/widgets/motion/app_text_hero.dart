import 'package:flutter/widgets.dart';
import 'package:flutter_bedrock/shared/extensions/context_x.dart';

/// The key of the text an [AppTextHero] flight shows (for tests).
const appTextHeroShuttleKey = ValueKey<String>('app-text-hero-shuttle');

/// A piece of text that flies between two routes as a shared element, its
/// size and weight blending from one style to the other: a list row's title
/// becoming the detail screen's heading.
///
/// ```dart
/// // List row                          // Detail screen
/// AppTextHero(tag: tag, text: name)    AppTextHero(tag: tag, text: name, style: headline)
/// ```
///
/// * Both sides use the same [tag], unique on screen.
/// * Both must exist on the routes' first frames, or nothing flies: when the
///   destination loads its data, seed it with the text the source already has.
/// * Under reduced motion the flight is off.
/// * Mid-flight the text is a single clipped line (the shuttle lerps the two
///   styles inside the hero's box); a long title reflows on landing.
/// * Bound a heading that sits outside a scroll view with [maxLines], so a
///   long title at large text sizes cannot push the content off screen.
class AppTextHero extends StatelessWidget {
  const AppTextHero({
    required this.tag,
    required this.text,
    this.style,
    this.maxLines,
    super.key,
  });

  final Object tag;
  final String text;

  /// Merged over the ambient `DefaultTextStyle`.
  final TextStyle? style;

  /// When set, the text stops at this many lines and ends with an ellipsis.
  /// Null (the default) wraps without limit.
  final int? maxLines;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !context.reduceMotion,
    child: Hero(
      tag: tag,
      flightShuttleBuilder: _shuttle,
      child: Text(
        text,
        style: style,
        maxLines: maxLines,
        overflow: maxLines == null ? null : TextOverflow.ellipsis,
      ),
    ),
  );

  static Widget _shuttle(
    BuildContext flightContext,
    Animation<double> animation,
    HeroFlightDirection direction,
    BuildContext fromContext,
    BuildContext toContext,
  ) {
    // The style each side's Text paints with. `TextStyle.lerp` asserts both
    // ends agree on `inherit` (a ListTile title inherits, a theme headline
    // does not); the shuttle's DefaultTextStyle is used as-is, never merged,
    // so pinning both to `inherit: false` changes nothing that is drawn.
    TextStyle resolve(BuildContext context) {
      final hero = context.findAncestorWidgetOfExactType<AppTextHero>();
      return DefaultTextStyle.of(
        context,
      ).style.merge(hero?.style).copyWith(inherit: false);
    }

    final from = resolve(fromContext);
    final to = resolve(toContext);
    // On push the animation runs 0 → 1 from → to; on pop it runs 1 → 0 with
    // from/to swapped, so order the styles to keep t = 1 on the detail side.
    final (begin, end) = direction == HeroFlightDirection.push
        ? (from, to)
        : (to, from);
    final text =
        toContext.findAncestorWidgetOfExactType<AppTextHero>()?.text ?? '';
    return AnimatedBuilder(
      animation: animation,
      builder: (context, _) => Align(
        alignment: AlignmentDirectional.topStart,
        child: DefaultTextStyle(
          style: TextStyle.lerp(begin, end, animation.value)!,
          maxLines: 1,
          softWrap: false,
          child: Text(text, key: appTextHeroShuttleKey),
        ),
      ),
    );
  }
}
