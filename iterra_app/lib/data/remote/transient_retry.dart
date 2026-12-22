import 'dart:async';

import 'api_exception.dart';

/// How a backend call is retried after a *transient* failure: no answer in
/// time, no connection, or HTTP 502/503/504.
///
/// Why: the deployed backend runs on Render's free plan, which sleeps after
/// 15 minutes without traffic. The first request wakes it, and the answer
/// can take up to about a minute. With one 10 s attempt that first request
/// always failed. With [coldStart], attempt n waits `base timeout × n`
/// (10 s, 20 s, 30 s) with a short pause between attempts, so a waking
/// server is given about 63 s in total, after which the normal error (and
/// its retry button) is shown. A phone with no network at all fails after
/// about 3 s (three immediate connection errors plus the pauses).
///
/// Only requests that are safe to send again use it: `GET /listings`, and
/// `POST /listings` *with* an Idempotency-Key (the server returns the
/// listing stored the first time instead of a duplicate). 4xx answers and
/// malformed answers are never retried.
class RetryPolicy {
  const RetryPolicy({
    required this.maxAttempts,
    this.timeoutFactors = const [1],
    this.pauses = const [],
    this.sleep = _delay,
  }) : assert(maxAttempts >= 1);

  /// One attempt, no retry (the behaviour before deployment).
  static const none = RetryPolicy(maxAttempts: 1);

  /// The default for the listing endpoints.
  static const coldStart = RetryPolicy(
    maxAttempts: 3,
    timeoutFactors: [1, 2, 3],
    pauses: [Duration(seconds: 1), Duration(seconds: 2)],
  );

  final int maxAttempts;

  /// Attempt n (from 0) waits `base timeout × timeoutFactors[n]` (the last
  /// factor repeats).
  final List<int> timeoutFactors;

  /// Pause before attempt n + 1 (the last pause repeats; none if empty).
  final List<Duration> pauses;

  /// Waits [d]. Tests replace it to avoid real pauses.
  final Future<void> Function(Duration d) sleep;

  static Future<void> _delay(Duration d) => Future<void>.delayed(d);

  /// Timeout of attempt [attempt] (from 0) for a base timeout [base].
  Duration timeoutFor(int attempt, Duration base) {
    final f = timeoutFactors.isEmpty ? 1 : timeoutFactors[attempt < timeoutFactors.length ? attempt : timeoutFactors.length - 1];
    return base * f;
  }

  Duration _pauseBefore(int attempt) =>
      pauses.isEmpty ? Duration.zero : pauses[attempt - 1 < pauses.length ? attempt - 1 : pauses.length - 1];

  /// Whether [e] may go away by itself if the same request is sent again.
  static bool isTransient(ApiException e) =>
      e.kind == ApiErrorKind.timeout ||
      e.kind == ApiErrorKind.network ||
      (e.kind == ApiErrorKind.server && const {502, 503, 504}.contains(e.statusCode));

  /// Runs [attempt] (given its attempt number and timeout) until it succeeds,
  /// fails with a non-transient error, or [maxAttempts] is reached; then the
  /// last error is thrown unchanged.
  Future<T> run<T>(Duration baseTimeout, Future<T> Function(int attempt, Duration timeout) attempt) async {
    for (var n = 0;; n++) {
      try {
        return await attempt(n, timeoutFor(n, baseTimeout));
      } on ApiException catch (e) {
        if (n + 1 >= maxAttempts || !isTransient(e)) rethrow;
      }
      await sleep(_pauseBefore(n + 1));
    }
  }
}
