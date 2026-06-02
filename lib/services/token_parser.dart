String? parseSetupToken() {
  final uri = Uri.base;

  String? clean(String? value) {
    if (value == null) return null;
    var text = value.trim();
    if (text.isEmpty) return null;
    while (text.startsWith('#')) text = text.substring(1).trim();
    while (text.startsWith('/')) text = text.substring(1).trim();
    if (text.isEmpty) return null;
    final lower = text.toLowerCase();
    if (lower == 'setup' || lower == 'index.html' || lower == 'web' || lower.contains('flutter_bootstrap')) return null;
    return text;
  }

  String? fromUri(Uri candidate) {
    for (final key in ['token', 'setup_token', 'setupToken']) {
      final value = clean(candidate.queryParameters[key]);
      if (value != null) return value;
    }
    final segments = candidate.pathSegments.map(clean).whereType<String>().where((s) => s.toLowerCase() != 'setup').toList();
    if (segments.isNotEmpty) return segments.last;
    return null;
  }

  final direct = fromUri(uri);
  if (direct != null) return direct;

  final fragment = uri.fragment.trim();
  if (fragment.isNotEmpty) {
    final normalized = fragment.startsWith('/') ? fragment : '/$fragment';
    final parsed = Uri.tryParse(normalized);
    final token = parsed == null ? clean(fragment) : fromUri(parsed);
    if (token != null) return token;
  }

  return null;
}
