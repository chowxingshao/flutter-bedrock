/// A domain entity — the shape the rest of the app (UI, controllers) works
/// with. It is intentionally free of JSON/serialization concerns; those live
/// in the data layer's DTOs, which map *into* entities like this one.
class Example {
  const Example({required this.id, required this.name});

  final int id;
  final String name;
}
