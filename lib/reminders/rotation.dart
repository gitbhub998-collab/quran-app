import 'content.dart';

/// Photos on the cards (the look list in card_renderer.dart).
const int kPhotoCount = 14;

/// Small seeded generator (not dart:math Random) so the order is the same on
/// every phone and every run, and a test can check it.
class SeededRandom {
  SeededRandom(int seed) : _state = seed & 0x7FFFFFFF;
  int _state;

  int nextInt(int bound) {
    _state = (_state * 1103515245 + 12345) & 0x7FFFFFFF;
    return (_state >> 8) % bound;
  }
}

/// A shuffled order of 0..n-1 for one pass through a list.
List<int> seededPermutation(int n, int seed) {
  final order = List<int>.generate(n, (i) => i);
  final r = SeededRandom(seed);
  for (var i = n - 1; i > 0; i--) {
    final j = r.nextInt(i + 1);
    final t = order[i];
    order[i] = order[j];
    order[j] = t;
  }
  return order;
}

/// Rotation: verse, then dhikr, then dua, then verse again. Each kind goes
/// through its own list in a new shuffled order every full pass, and the
/// background photo follows a shuffled order of all photos every 14 cards.
/// Same seq always gives the same card.
class RotationItem {
  const RotationItem(this.kind, this.index, this.photo);
  final int kind; // 0 verse, 1 dhikr, 2 dua
  final int index; // position in that kind's list
  final int photo; // 0..kPhotoCount-1
}

RotationItem rotationFor(int seq) {
  final kind = seq % 3;
  final j = seq ~/ 3; // how many cards of this kind came before
  final len = kKindLengths[kind];
  final index = seededPermutation(len, (j ~/ len) * 3 + kind + 1)[j % len];
  final photo = seededPermutation(kPhotoCount, (seq ~/ kPhotoCount) * 7 + 1000003)[seq % kPhotoCount];
  return RotationItem(kind, index, photo);
}

/// Number of entries in verses, dhikr and duas, in kind order.
final List<int> kKindLengths = [kVerses.length, kDhikr.length, kDuas.length];
