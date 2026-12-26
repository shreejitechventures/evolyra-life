import 'dart:convert';

class InkStroke {
  InkStroke(this.color, List<List<double>> points) : points = List.unmodifiable(points.map(List<double>.unmodifiable));
  final int color;
  final List<List<double>> points;
}

class InkPage {
  InkPage([List<InkStroke> strokes = const []]) : strokes = List.unmodifiable(strokes);
  final List<InkStroke> strokes;
  static const maxPoints = 20000;
  int get pointCount => strokes.fold(0,(total,s) => total+s.points.length);
  String encode() => jsonEncode({'v':1,'strokes':strokes.map((s) => {'color':s.color,'points':s.points}).toList()});
  factory InkPage.decode(String value) {
    if (value.isEmpty) return InkPage();
    if (value.length > 2800000) throw const FormatException('Notebook too large.');
    final map = jsonDecode(value);
    if (map is! Map || map['v'] != 1 || map['strokes'] is! List) throw const FormatException('Unsupported notebook.');
    final result = <InkStroke>[];
    var total = 0;
    for (final s in map['strokes'] as List) {
      if (s is! Map || s['color'] is! int || (s['color'] as int) < 0 || (s['color'] as int) > 3 || s['points'] is! List) {
        throw const FormatException('Invalid stroke.');
      }
      final points = <List<double>>[];
      for (final p in s['points'] as List) {
        if (++total > maxPoints || p is! List || p.length != 2 || p.any((v) => v is! num || !v.isFinite || v < 0 || v > 1)) {
          throw const FormatException('Invalid notebook point.');
        }
        points.add(p.map((v) => (v as num).toDouble()).toList());
      }
      if (points.isNotEmpty) result.add(InkStroke(s['color'] as int,points));
    }
    return InkPage(result);
  }
}
