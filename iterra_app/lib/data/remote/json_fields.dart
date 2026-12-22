/// Strict reading of a JSON object: a missing or mistyped field throws a
/// [FormatException], which the API layer turns into a "bad response".
extension JsonFields on Map<String, dynamic> {
  T read<T>(String key) {
    final v = this[key];
    if (v is! T) throw FormatException('Field "$key" is missing or has the wrong type', this);
    return v;
  }

  DateTime date(String key) {
    final v = DateTime.tryParse(read<String>(key));
    if (v == null) throw FormatException('Field "$key" is not a date', this[key]);
    return v.toUtc();
  }

  DateTime? dateOrNull(String key) => this[key] == null ? null : date(key);

  Map<String, dynamic> object(String key) => read<Map<String, dynamic>>(key);

  Map<String, dynamic>? objectOrNull(String key) => read<Map<String, dynamic>?>(key);

  List<T> list<T>(String key, T Function(Map<String, dynamic> json) parse) =>
      [for (final e in read<List<dynamic>>(key)) parse(e as Map<String, dynamic>)];
}
