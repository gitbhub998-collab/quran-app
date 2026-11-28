import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/reciters/data.dart';
import 'package:quran_app/reciters/quran_controller.dart';

void main() {
  test('reciters list matches the verified data', () {
    expect(kReciters.where((r) => r.country == 'eg').length, 7);
    expect(kReciters.where((r) => r.country == 'sa').length, 5);
    expect(kSurahs.length, 114);
  });

  test('surahs available per reciter', () {
    final minshawi = kReciters.firstWhere((r) => r.id == 'muhammad-minshawi_r4');
    final refaat = kReciters.firstWhere((r) => r.id == 'muhammad-refaat_r1');
    final basit = kReciters.firstWhere((r) => r.id == 'abdulbasit-abdulsamad_r3');
    expect(surahsOf(minshawi).length, 110);
    expect(surahsOf(refaat).length, 31);
    expect(surahsOf(basit).length, 114);
  });

  test('audio url uses a three digit surah number', () {
    final basit = kReciters.firstWhere((r) => r.id == 'abdulbasit-abdulsamad_r3');
    expect(surahFileUrl(basit, 2), 'https://cdn.mp3quran.net/audio/abdulbasit-abdulsamad/r3/002.mp3');
  });
}
