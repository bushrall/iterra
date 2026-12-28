// What the app collects and sends for my recommendations, the search that
// keeps its wilaya, and what an older backend answers to a moderator.

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:iterra/data/models/search_filters.dart';
import 'package:iterra/data/remote/iterra_api.dart';
import 'package:iterra/data/remote/moderation_dto.dart';
import 'package:iterra/data/remote/transient_retry.dart';
import 'package:iterra/features/discovery/taste_log.dart';

void main() {
  final sent = <Map<String, dynamic>>[];
  var status = 204;

  TasteLog log({bool active = true}) {
    final client = MockClient((r) async {
      sent.add(jsonDecode(r.body) as Map<String, dynamic>);
      return http.Response(status == 204 ? '' : '{}', status);
    });
    final l = TasteLog(IterraApi(client: client, baseUrl: 'http://x', retry: RetryPolicy.none), every: const Duration(hours: 1))..active = active;
    addTearDown(l.dispose);
    return l;
  }

  setUp(() {
    sent.clear();
    status = 204;
  });

  test('looks at one item are one line, shown counts once for each launch', () async {
    final l = log()
      ..shown('srv7')
      ..shown('srv7')
      ..opened('srv7')
      ..stayed('srv7', const Duration(seconds: 20))
      ..stayed('srv7', const Duration(hours: 9))
      ..shown('d12');
    await l.flush();
    await l.flush();
    expect(sent, hasLength(1), reason: 'nothing left for the second');
    expect(sent.single['listings'], [
      {'listing_id': 7, 'shown': 1, 'opened': 1, 'seconds': 320},
    ]);
  });

  test('typing refines one search', () async {
    final l = log();
    for (final q in ['k', 'ke', 'kettle']) {
      l.searched(SearchFilters(query: q, wilayas: const {'oran'}));
    }
    l.searched(const SearchFilters());
    await l.flush();
    final search = (sent.single['searches'] as List).single as Map;
    expect(search['text'], 'kettle');
    expect(search['wilaya_ids'], ['oran']);
  });

  test('nobody signed in: nothing is collected or sent', () async {
    final l = log(active: false)
      ..opened('srv7')
      ..searched(const SearchFilters(query: 'x'));
    await l.flush();
    l.active = true;
    await l.flush();
    expect(sent, isEmpty);
  });

  test('an older backend is asked once', () async {
    status = 404;
    final l = log()..opened('srv7');
    await l.flush();
    l.opened('srv8');
    await l.flush();
    expect(sent, hasLength(1));
  });

  test('a decision written by an older backend', () {
    final a = ModerationActionDto.fromJson({
      'moderator_name': 'Amel',
      'action': 'warn',
      'note': '',
      'until': null,
      'created_at': '2026-12-24T10:00:00Z',
    });
    expect((a.reason, a.previousStatus, a.newStatus, a.reportId), ('', '', '', null));
  });
}
