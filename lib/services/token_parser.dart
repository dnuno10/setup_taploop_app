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
    if (lower == 'setup' || lower == 'index.html' || lower == 'web') return null;
    if (lower.contains('flutter_bootstrap')) return null;

    return text;
  }

  String? fromUri(Uri candidate) {
    for (final key in ['token', 'setup_token', 'setupToken']) {
      final value = clean(candidate.queryParameters[key]);
      if (value != null) return value;
    }

    final segments = candidate.pathSegments
        .map(clean)
        .whereType<String>()
        .where((segment) => segment.toLowerCase() != 'setup')
        .toList();

    if (segments.isNotEmpty) return segments.last;
    return null;
  }

  final directToken = fromUri(uri);
  if (directToken != null) return directToken;

  final fragment = uri.fragment.trim();
  if (fragment.isNotEmpty) {
    final normalized = fragment.startsWith('/') ? fragment : '/$fragment';
    final fragmentUri = Uri.tryParse(normalized);
    final fragmentToken = fragmentUri == null ? clean(fragment) : fromUri(fragmentUri);
    if (fragmentToken != null) return fragmentToken;
  }

  return null;
}
