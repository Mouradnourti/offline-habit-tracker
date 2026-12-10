/// Cloze deletions, Anki style: "The {{c1::heart}} pumps {{blood::what?}}".
/// A card whose front contains a cloze hides the marked words until the
/// answer is shown. Pure Dart.
library;

final _cloze = RegExp(r'\{\{(?:c\d+::)?(.+?)(?:::(.+?))?\}\}', dotAll: true);

bool hasCloze(String text) => _cloze.hasMatch(text);

/// The text with every cloze replaced by "[…]" (or "[hint]").
String clozeFront(String text) => text.replaceAllMapped(
    _cloze, (m) => m.group(2) != null ? '[${m.group(2)}]' : '[…]');

/// The text with every cloze replaced by its answer.
String clozeBack(String text) => text.replaceAllMapped(_cloze, (m) => m.group(1)!);
