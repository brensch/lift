/// Everyone's accepted motivational quotes, kept on the phone so a workout
/// starts with one whether or not there is signal. Read again at most twice
/// a day, when the app opens an account or a workout starts (for the next
/// one).
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../gen/workout/v1/workout.pb.dart';
import '../logic/clock.dart';
import 'app_logger.dart';

class QuoteBook {
  QuoteBook._();

  static final QuoteBook instance = QuoteBook._();

  static const _quotesKey = 'quote_book';
  static const _readAtKey = 'quote_book_read_at_ms';
  static const _keptFor = Duration(hours: 12);

  List<Quote> _quotes = const [];
  bool _opened = false;
  bool _reading = false;

  /// Empty until they have been read once.
  List<Quote> get quotes => _quotes;

  /// The kept ones off the phone, then [read] from the server if they are
  /// old. Never throws: what is kept stays until a read works.
  Future<void> refresh(Future<ListQuotesResponse> Function() read) async {
    if (_reading) return;
    _reading = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!_opened) {
        _opened = true;
        final kept = prefs.getString(_quotesKey);
        if (kept != null) {
          _quotes = ListQuotesResponse.fromBuffer(base64Decode(kept)).quotes;
        }
      }
      final age = Clock.nowMs() - (prefs.getInt(_readAtKey) ?? 0);
      if (age >= 0 && age < _keptFor.inMilliseconds) return;
      final answer = await read();
      _quotes = answer.quotes;
      await prefs.setString(_quotesKey, base64Encode(answer.writeToBuffer()));
      await prefs.setInt(_readAtKey, Clock.nowMs());
    } catch (e) {
      AppLogger.instance.warn('Quotes', 'not read', {'error': e.toString()});
    } finally {
      _reading = false;
    }
  }
}
