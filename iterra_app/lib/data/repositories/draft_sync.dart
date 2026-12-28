import 'package:flutter/foundation.dart';

import '../local/draft_local_data_source.dart';
import '../remote/api_exception.dart';
import '../remote/iterra_api.dart';

/// Keeps the drafts of this phone and those of the account the same. The
/// phone comes first: everything is written there, also without a
/// connection, and sent when there is one. The version edited last wins.
class DraftSync {
  DraftSync(this._api, this._store);

  final IterraApi _api;
  final DraftLocalDataSource _store;

  /// The server is from before drafts were kept there.
  bool _unsupported = false;
  Future<void>? _running;

  /// Sends what changed here and fetches what changed elsewhere, for the
  /// drafts of [owner]. True when the drafts on the phone changed. Never
  /// throws: a draft that could not be sent waits for the next time.
  /// [open]: the draft in the form, which is not touched.
  Future<bool> run(int owner, {String? open}) async {
    if (_unsupported) return false;
    // One after the other: two runs would send everything twice.
    while (_running != null) {
      await _running;
    }
    final run = _run(owner, open);
    _running = run.then((_) {}, onError: (_) {});
    try {
      return await run;
    } on ApiException catch (e) {
      if (e.statusCode == 404) _unsupported = true;
      debugPrint('Iterra: drafts not synchronised ($e)');
    } catch (e) {
      debugPrint('Iterra: drafts not synchronised ($e)');
    } finally {
      _running = null;
    }
    return false;
  }

  Future<bool> _run(int owner, String? open) async {
    var changed = false;
    final remote = {for (final d in await _api.drafts()) d.draft.id: d};
    for (final id in await _store.deletions(owner)) {
      if (remote.remove(id) != null) await _api.deleteDraft(id);
      await _store.forgetDeletion(owner, id);
    }
    for (final local in await _store.states(owner)) {
      final there = remote.remove(local.id);
      final edited = local.syncedAt != local.updatedAt;
      if (!edited && local.id == open) continue;
      if (edited) {
        // Read again: it may have been changed or deleted meanwhile.
        final draft = await _store.getById(local.id);
        if (draft == null) continue;
        try {
          final kept = await _api.saveDraft(draft, editedAt: DateTime.fromMillisecondsSinceEpoch(local.updatedAt, isUtc: true));
          if (kept == null || kept.editedAt.millisecondsSinceEpoch <= local.updatedAt) {
            await _store.markSynced(local.id, local.updatedAt);
          } else if (local.id != open) {
            changed = await _store.putRemote(owner, kept, ifUpdatedAt: local.updatedAt) || changed;
          }
        } on ApiException catch (e) {
          if (!e.isRefusal) rethrow;
          debugPrint('Iterra: a draft stays on this phone only ($e)');
        }
      } else if (there == null) {
        // Published or deleted on another phone.
        changed = await _store.deleteUnedited(local.id, updatedAt: local.updatedAt) || changed;
      } else if (there.editedAt.millisecondsSinceEpoch > local.updatedAt) {
        changed = await _store.putRemote(owner, there, ifUpdatedAt: local.updatedAt) || changed;
      }
    }
    for (final there in remote.values) {
      // The open one was deleted here while it was fetched.
      if (there.draft.id == open || (await _store.deletions(owner)).contains(there.draft.id)) continue;
      changed = await _store.putRemote(owner, there) || changed;
    }
    return changed;
  }
}
