/// Page selection and preview settings. The checkout API quotes confirmed prices.
class PrintSelection {
  PrintSelection(int pageCount)
    : included = List.filled(pageCount, true),
      colour = List.filled(pageCount, false);
  List<bool> included;
  List<bool> colour;
  int copies = 1;
  String paper = 'A4';
  String sides = 'Single-sided';
  String binding = 'Long edge';
  String orientation = 'Portrait';
  String scaling = 'Fit to page';
  String finishing = 'None';
  String perSheet = '1';
  bool collated = true;
  List<int> get pages => [
    for (var i = 0; i < included.length; i++)
      if (included[i]) i + 1,
  ];
  List<int> get colourPages => [
    for (var i = 0; i < included.length; i++)
      if (included[i] && colour[i]) i + 1,
  ];
  int get count => pages.length;
  int get colourCount => colourPages.length;
  int quote({int bw = 2, int clr = 5}) =>
      copies * ((count - colourCount) * bw + colourCount * clr);
  bool applyRange(String value) {
    final picked = <int>{};
    for (final part in value.split(',')) {
      final terms = part.trim().split('-');
      if (terms.length > 2) return false;
      final first = int.tryParse(terms.first.trim());
      final last = int.tryParse(terms.last.trim());
      if (first == null ||
          last == null ||
          first < 1 ||
          last < first ||
          last > included.length)
        return false;
      for (var i = first; i <= last; i++) {
        picked.add(i);
      }
    }
    included = List.generate(included.length, (i) => picked.contains(i + 1));
    return true;
  }
}
