/// Highlight analizlerinde mevki önerisi — kesin mevki değil, uyum etiketi.
bool isHighlightPositionCompat({
  String? analysisVersion,
  String? analysisType,
}) {
  if (analysisVersion == 'highlight_v1') return true;
  final t = analysisType ?? '';
  return t.startsWith('highlight');
}

String positionCompatLabel(String? position, {bool en = false}) {
  final p = (position ?? '').trim();
  if (p.isEmpty) return '—';
  return en ? 'Fits $p' : '$p uyumlu';
}

String displayPositionLabel({
  required String position,
  String? recommendedPosition,
  String? analysisVersion,
  String? analysisType,
  bool en = false,
}) {
  if (isHighlightPositionCompat(
    analysisVersion: analysisVersion,
    analysisType: analysisType,
  )) {
    final rec = (recommendedPosition ?? position).trim();
    if (rec.isNotEmpty) return positionCompatLabel(rec, en: en);
  }
  return position;
}
