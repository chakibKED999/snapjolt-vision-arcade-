import 'package:flutter_test/flutter_test.dart';
import 'package:snapjolt/core/domain.dart';

void main() {
  test('Ranking uses competition positions for ties', () {
    final rows = Standing.rankRows([
      for (final (i, v) in [80, 80, 25, 11, 11].indexed)
        (
          '$i',
          <String, dynamic>{'nickname': 'P$i', 'points': v, 'avatar': 'echo'},
        ),
    ]);
    expect(rows.map((r) => r.rank), [1, 1, 3, 4, 4]);
  });
}
