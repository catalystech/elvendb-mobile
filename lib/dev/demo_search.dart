// Demo only: lets Home's search be seen failing. Nothing in here is
// reachable in a normal build.

class DemoSearch {
  DemoSearch._();

  /// What the demo person searched for before.
  static const recent = ['LED', '恒通'];

  /// The text to look for: what was typed without the marks below.
  static String text(String q) => q.replaceAll(RegExp(r'!+$'), '').trim();

  /// "LED!!" fails every place searched; "LED!" fails the customers
  /// table and the people, and searches the rest for "LED".
  static void reach(String q, String place) {
    if (q.endsWith('!!') ||
        (q.endsWith('!') && (place == 'customers' || place == 'people'))) {
      throw StateError('The demo is told to fail this search');
    }
  }
}
