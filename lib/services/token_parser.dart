String? parseSetupToken() {
  final uri = Uri.base;

  final fromQuery = uri.queryParameters['token'];
  if (fromQuery != null && fromQuery.trim().isNotEmpty) return fromQuery.trim();

  final segments = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
  if (segments.isNotEmpty) return segments.last.trim();

  final fragment = uri.fragment.trim();
  if (fragment.isNotEmpty) {
    final fragUri = Uri.tryParse(fragment.startsWith('/') ? fragment : '/$fragment');
    final fragToken = fragUri?.queryParameters['token'];
    if (fragToken != null && fragToken.trim().isNotEmpty) return fragToken.trim();

    final fragSegments = fragUri?.pathSegments.where((s) => s.trim().isNotEmpty).toList() ?? [];
    if (fragSegments.isNotEmpty) return fragSegments.last.trim();
  }

  return null;
}
