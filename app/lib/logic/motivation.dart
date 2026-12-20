/// The workout's motivational quote: one of everyone's ([QuoteBook]),
/// picked at random when a workout starts and recorded with it, so it stays
/// the same for that workout and can be read back afterwards.
library;

import 'dart:math';

import '../gen/copy.dart';
import '../gen/workout/v1/workout.pb.dart';
import '../services/quote_book.dart';

/// A quote, and the username of whoever came up with it.
typedef Motivation = ({String text, String by});

/// The quotes the app comes with.
List<Motivation> get _ours => [
  for (final text in copy.motivation.quotes)
    (text: text, by: copy.motivation.quotesBy),
];

/// A quote for a workout about to start: one of everyone's, or of the app's
/// own until the phone has read those.
Motivation randomMotivation() {
  final everyones = [
    for (final q in QuoteBook.instance.quotes) (text: q.text, by: q.username),
  ];
  final quotes = everyones.isEmpty ? _ours : everyones;
  return quotes.isEmpty
      ? (text: '', by: '')
      : quotes[Random().nextInt(quotes.length)];
}

/// [workout]'s quote. One started before quotes were recorded has none of
/// its own: it is given one by its id, the same every time it is asked. One
/// from before whose it was got recorded is one of the app's own.
Motivation motivationFor(Workout workout) {
  if (workout.motivation.isNotEmpty) {
    return (
      text: workout.motivation,
      by: workout.motivationBy.isEmpty
          ? copy.motivation.quotesBy
          : workout.motivationBy,
    );
  }
  final quotes = _ours;
  if (quotes.isEmpty) return (text: '', by: '');
  final sum = workout.id.codeUnits.fold<int>(0, (sum, unit) => sum + unit);
  return quotes[sum % quotes.length];
}

/// Who it is by, as shown under it: "- brend".
String motivationBy(Motivation m) =>
    copy.motivation.by.replaceAll('{name}', m.by);
