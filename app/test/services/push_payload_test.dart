import 'package:flutter_test/flutter_test.dart';
import 'package:schlift/services/push_service.dart';
import 'package:schlift/widgets/push_prompt.dart';

void main() {
  test('an ask to train reads as a prompt with its two answers', () {
    final payload = PushPayload.parse(
      '{"v":1,"kind":"join_request","group":"join-r","expires_at_ms":5000,'
      '"show_in_app":false,"prompt":{"title":"Train with alice?","body":"b",'
      '"actions":[{"label":"Not now","do":"respond_join_request",'
      '"args":{"request_id":"r","accept":false}},{"label":"Join",'
      '"do":"respond_join_request","args":{"request_id":"r","accept":true},'
      '"primary":true}]}}',
    )!;
    expect(payload.group, 'join-r');
    expect(payload.expiredAt(4999), isFalse);
    expect(payload.expiredAt(5000), isTrue);
    final prompt = payload.prompt!;
    expect(prompt.title, 'Train with alice?');
    expect(prompt.actions.map((a) => a.label), ['Not now', 'Join']);
    expect(prompt.actions.last.primary, isTrue);
    expect(prompt.actions.last.args['accept'], isTrue);
  });

  test('what the app does not know is left out, and a newer one is not read', () {
    final actions = PushActions(
      respondJoinRequest: (_, _) async {},
      joinInvite: (_) async {},
      open: (_) {},
      openSuggestion: (_) async {},
      openChanges: (_) async {},
    );
    final payload = PushPayload.parse(
      '{"v":1,"open":"/lifts","prompt":{"title":"t","actions":['
      '{"label":"Fly","do":"fly"},{"label":"Go","do":"open","args":{"path":"/history"}},'
      '{"label":"Join","do":"join_invite","args":{}}]}}',
    )!;
    expect(payload.open, '/lifts');
    expect(payload.expiredAt(1 << 52), isFalse);
    expect(payload.prompt!.actions.where(actions.knows).map((a) => a.label), [
      'Go',
    ]);
    expect(PushPayload.parse('{"v":2,"kind":"x"}'), isNull);
    expect(PushPayload.parse('not json'), isNull);
    expect(PushPayload.parse(null), isNull);
  });

  test('a suggestion carries its id, to open it by', () {
    final payload = PushPayload.parse(
      '{"v":1,"kind":"suggested","group":"suggestion-s1","suggestion_id":"s1"}',
    )!;
    expect(payload.suggestionId, 's1');
    expect(PushPayload.parse('{"v":1}')!.suggestionId, isEmpty);
  });

  test('changes sent open Home; one used opens nothing', () {
    final sent = PushPayload.parse(
      '{"v":1,"kind":"change_sent","group":"changes-u2","change_id":"c1",'
      '"from_id":"u2"}',
    )!;
    expect(sent.changesSent, isTrue);
    expect(sent.changeId, 'c1');
    final used = PushPayload.parse(
      '{"v":1,"kind":"change_used","group":"change-used-u1","change_id":"c1",'
      '"owner_id":"u1"}',
    )!;
    expect(used.changesSent, isFalse);
    expect(used.open, isNull);
    expect(used.suggestionId, isEmpty);
  });
}
