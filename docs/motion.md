# Motion ready for your project

Motor and flutter_animate are included. Removing the sample animated-counter widget does not remove the engines, presets or reduced-motion support.

- Use `AppMotion.press` for responsive spring motion and `AppMotion.count` for smoothly changing values.
- Resolve Motor presets with `AppMotion.resolve(context, preset)` so OS reduced motion becomes `NoMotion`.
- Use `AppReveal` / `AppReveal.list` for entrance/stagger effects. They skip motion when requested by the OS.
- Use `AppPressable` for press feedback and `AppContentTransition` for changing content.
- For custom native animation controllers, use the duration/offset/curve helpers on AppMotion.

Build a counter or animated bar in your feature:

```dart
SingleMotionBuilder(
  motion: AppMotion.resolve(context, AppMotion.count),
  value: total.toDouble(),
  builder: (context, value, child) => Text(value.round().toString()),
)
```

Import `package:motor/motor.dart` and `shared/theme/app_motion.dart`. The target may change during an animation; Motor retargets it. Keep finite mount reveals out of recycled list rows unless replay is intentional.

The native catalog's Motion page demonstrates a spring-sized element and replayable entrance effect, with a reduced-motion control. It is consumer example code, not a required product component. Motion presets and engines need no backend or optional service initialization.
