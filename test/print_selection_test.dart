import 'package:flutter_test/flutter_test.dart';
import 'package:printlabs/models/print_selection.dart';

void main() {
  test('page range and per-page colour affect the quote', () {
    final model = PrintSelection(12);
    expect(model.applyRange('1-3, 5, 8-10'), isTrue);
    expect(model.pages, [1, 2, 3, 5, 8, 9, 10]);
    model.colour[0] = true;
    model.colour[4] = true;
    model.colour[11] = true; // excluded page must not affect quote
    model.copies = 2;
    expect(model.colourPages, [1, 5]);
    expect(model.quote(), 40);
    expect(model.applyRange('0-4'), isFalse);
    expect(model.applyRange('1-13'), isFalse);
    expect(model.applyRange('2-1'), isFalse);
    expect(model.count, 7);
  });
}
