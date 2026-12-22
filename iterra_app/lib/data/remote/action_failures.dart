import 'dart:async';

import 'api_exception.dart';

/// Where the live controllers report an action the backend refused or that
/// did not reach it. The app shows each one as a short message, whatever
/// screen or design is open (see `app.dart`).
class ActionFailures {
  final _controller = StreamController<ApiException>.broadcast();

  Stream<ApiException> get stream => _controller.stream;

  void add(ApiException failure) {
    if (!_controller.isClosed) _controller.add(failure);
  }

  /// Runs [action]; a failure is reported and comes back as null.
  Future<T?> guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on ApiException catch (e) {
      add(e);
      return null;
    }
  }

  void close() => _controller.close();
}
