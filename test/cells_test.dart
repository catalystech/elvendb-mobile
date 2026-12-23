import 'package:elvendb/base/cells.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('money', () {
    expect(Cells.major(1500, 1), '1500');
    expect(Cells.major(20000, 1), '20000');
    expect(Cells.major(0, 100), '0');
    expect(Cells.major(150050, 100), '1500.5');
    expect(Cells.major(12860000, 100), '128600');
    expect(Cells.major(1234, 1000), '1.234');
    expect(Cells.major(-50, 100), '-0.5');
    for (final (m, p) in [
      (1500, 1),
      (150050, 100),
      (1234, 1000),
      (4280050, 100),
      (-5, 100),
      (7, 100),
    ]) {
      expect(Cells.minor(Cells.major(m, p), p), m);
    }
    expect(Cells.number('12,50'), 12.5);
    expect(Cells.number('1,250'), 1250);
    expect(Cells.number('1,250.75'), 1250.75);
    expect(Cells.number('1,2,3'), null);
    expect(Cells.number('abc'), null);
    expect(Cells.grouped('1440000.5'), '1,440,000.5');
  });
}
