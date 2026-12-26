import 'package:flutter_test/flutter_test.dart';
import 'package:movienight/src/store.dart';
import 'package:movienight/src/updater.dart';

void main() {
  test('scores are shown like the website', () {
    expect(fmt(8), '8');
    expect(fmt(7.25), '7.3');
    expect(fmt(6.04), '6');
    expect(fmt2(7.5), '7.50');
  });

  test('next part titles', () {
    expect(nextTitle('Rocky'), 'Rocky 2');
    expect(nextTitle('Saw 3'), 'Saw 4');
    expect(nextTitle('The Godfather Part II'), 'The Godfather Part III');
    expect(nextTitle('2001'), '2001 Part 2');
  });

  test('initials', () {
    expect(initials('alex godly'), 'AG');
    expect(initials('  sara '), 'S');
    expect(initials(''), '?');
  });

  test('release versions compare by number', () {
    expect(isNewerVersion('movienight-app-v1.0.1', '1.0.0'), isTrue);
    expect(isNewerVersion('movienight-app-v1.0.0', '1.0.0'), isFalse);
    expect(isNewerVersion('movienight-app-v1.10.0', '1.9.3'), isTrue);
    expect(isNewerVersion('movienight-app-v0.9.0', '1.0.0'), isFalse);
  });

  test('week ranges start on Monday', () {
    final r = periodRange('week');
    expect(DateTime.fromMillisecondsSinceEpoch(r.start).weekday, DateTime.monday);
    expect(r.end - r.start, greaterThanOrEqualTo(7 * 24 * 3600 * 1000 - 3600 * 1000));
    expect(periodRange('all').label, 'All time');
  });
}
