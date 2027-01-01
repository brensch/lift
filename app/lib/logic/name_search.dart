/// Whether what is typed in a list's search is one of [names]: each of its
/// words is there, in any order, however the name is hyphenated and whether
/// or not it is said as a plural. "muscle up", "muscle-ups" and "muscleup"
/// all find Muscle-Up. Nothing typed finds everything.
bool nameMatches(String typed, Iterable<String> names) {
  final asked = _words(typed);
  return asked.isEmpty ||
      names.any((name) {
        final words = _words(name);
        final joined = words.join();
        bool there(String word) =>
            words.any((w) => w.contains(word)) ||
            // Long enough not to be found by chance where two words meet.
            word.length >= 5 && joined.contains(word);
        return asked.every(
          (word) =>
              there(word) ||
              word.length > 2 &&
                  word.endsWith('s') &&
                  there(word.substring(0, word.length - 1)),
        );
      });
}

final _apart = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
final _apostrophe = RegExp("['’]");

List<String> _words(String text) => [
  for (final word
      in text.toLowerCase().replaceAll(_apostrophe, '').split(_apart))
    if (word.isNotEmpty) word,
];
