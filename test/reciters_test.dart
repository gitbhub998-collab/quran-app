import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/reciters/data.dart';
import 'package:quran_app/reciters/quran_controller.dart';

void main() {
  test('reciters list matches the verified data', () {
    expect(kReciters.where((r) => r.country == 'eg').length, 10);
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

  test('added Egyptian reciters have real surah lists and addresses', () {
    final beh = kReciters.firstWhere((r) => r.id == 'kamel-behtimy_archive');
    final shahat = kReciters.firstWhere((r) => r.id == 'shahat-anwar_archive');
    final sayyad = kReciters.firstWhere((r) => r.id == 'shaban-sayyad_r1');
    expect(surahsOf(beh).length, 77);
    expect(surahsOf(shahat).length, 114);
    expect(surahsOf(sayyad).length, 65);
    expect(surahFileUrl(sayyad, 2), 'https://cdn.mp3quran.net/audio/shaban-sayyad/r1/002.mp3');
    expect(surahFileUrl(shahat, 114), 'https://archive.org/download/way2sona_20151219_2128/114.mp3');
    expect(surahFileUrl(beh, 2).startsWith('https://archive.org/download/20240303_20240303_2247/'), true);
    expect(Uri.parse(surahFileUrl(beh, 2)).pathSegments.last.endsWith('.mp3'), true);
    for (final s in surahsOf(beh)) {
      expect(beh.files.containsKey(s.number), true);
    }
  });
}
