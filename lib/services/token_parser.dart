String? parseSetupToken() {
  final uri = Uri.base;

  String? clean(String? value) {
    if (value == null) return null;

    var text = value.trim();
    if (text.isEmpty) return null;

    while (text.startsWith('#')) {
      text = text.substring(1).trim();
    }

    while (text.startsWith('/')) {
      text = text.substring(1).trim();
    }

    if (text.isEmpty) return null;

    // Evita devolver rutas genéricas.
    final lower = text.toLowerCase();
    if (lower == 'setup' || lower == 'index.html' || lower == 'web') return null;

    return text;
  }

  String? fromUri(Uri candidate) {
    final queryToken = clean(candidate.queryParameters['token']);
    if (queryToken != null) return queryToken;

    final setupToken = clean(candidate.queryParameters['setup_token']);
    if (setupToken != null) return setupToken;

    final sessionToken = clean(candidate.queryParameters['setupToken']);
    if (sessionToken != null) return sessionToken;

    final segments = candidate.pathSegments
        .map(clean)
        .whereType<String>()
        .where((segment) => segment != 'setup')
        .toList();

    if (segments.isNotEmpty) return segments.last;

    return null;
  }

  final directToken = fromUri(uri);
  if (directToken != null) return directToken;

  final fragment = uri.fragment.trim();
  if (fragment.isNotEmpty) {
    final normalizedFragment = fragment.startsWith('/') ? fragment : '/$fragment';
    final fragmentUri = Uri.tryParse(normalizedFragment);
    final fragmentToken = fragmentUri == null ? clean(fragment) : fromUri(fragmentUri);
    if (fragmentToken != null) return fragmentToken;
  }

  return null;
}
