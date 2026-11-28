import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/radio/stations.dart';

void main() {
  test('two stations with https urls', () {
    expect(kStations.length, 2);
    for (final s in kStations) {
      expect(Uri.parse(s.url).scheme, 'https');
      expect(s.title.isNotEmpty, true);
    }
    expect(kStations.map((s) => s.id).toSet().length, 2);
  });
}
