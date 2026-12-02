import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import '../radio/radio_controller.dart';
import 'data.dart';

String surahFileUrl(ReciterData r, int surah) =>
    r.files[surah] ?? '${r.server}${surah.toString().padLeft(3, '0')}.mp3';

/// The surahs a reciter has, in order.
List<SurahInfo> surahsOf(ReciterData r) => r.surahs.isEmpty
    ? kSurahs
    : kSurahs.where((s) => r.surahs.contains(s.number)).toList();

/// Plays surahs of a reciter on the shared player. Next, previous and
/// automatic advance work through one playlist per reciter.
class QuranController extends ChangeNotifier {
  QuranController() {
    final p = RadioController.shared.player;
    _subs.add(p.playerStateStream.listen((s) {
      if (!active) return;
      playing = s.playing;
      loading = s.processingState == ProcessingState.loading ||
          s.processingState == ProcessingState.buffering;
      if (s.processingState == ProcessingState.ready) failed = false;
      notifyListeners();
    }));
    _subs.add(p.positionStream.listen((d) {
      if (!active) return;
      position = d;
      notifyListeners();
    }));
    _subs.add(p.durationStream.listen((d) {
      if (!active) return;
      duration = d;
      notifyListeners();
    }));
    _subs.add(p.currentIndexStream.listen((i) {
      if (!active || i == null || i >= queue.length) return;
      index = i;
      notifyListeners();
    }));
    _subs.add(p.errorStream.listen((_) {
      if (!active) return;
      failed = true;
      loading = false;
      notifyListeners();
    }));
    RadioController.onStart = () {
      if (active) {
        active = false;
        playing = false;
        notifyListeners();
      }
    };
  }

  static final QuranController shared = QuranController();

  /// file:// uri of the logo used as notification artwork (set at startup).
  static Uri? artUri;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _sleepTicker;

  ReciterData? reciter;
  List<SurahInfo> queue = const [];
  int index = 0;
  bool active = false;
  bool playing = false;
  bool loading = false;
  bool failed = false;
  Duration position = Duration.zero;
  Duration? duration;
  double speed = 1.0;
  Duration? sleepRemaining;

  AudioPlayer get _player => RadioController.shared.player;
  SurahInfo? get surah => (active && index < queue.length) ? queue[index] : null;

  Future<void> start(ReciterData r, int surahNumber) async {
    final list = surahsOf(r);
    var i = list.indexWhere((s) => s.number == surahNumber);
    if (i < 0) i = 0;
    RadioController.shared.release();
    reciter = r;
    queue = list;
    index = i;
    active = true;
    failed = false;
    loading = true;
    playing = false;
    position = Duration.zero;
    duration = null;
    notifyListeners();
    try {
      await _player.setAudioSources(
        [
          for (final s in list)
            AudioSource.uri(
              Uri.parse(surahFileUrl(r, s.number)),
              tag: MediaItem(
                id: surahFileUrl(r, s.number),
                title: 'سورة ${s.name}',
                artist: r.name,
                album: 'واستقم',
                artUri: artUri,
              ),
            ),
        ],
        initialIndex: i,
      );
      await _player.setSpeed(speed);
      unawaited(_player.play());
    } catch (_) {
      failed = true;
      loading = false;
      notifyListeners();
    }
  }

  Future<void> toggle() async {
    if (!active) return;
    if (failed) {
      await start(reciter!, queue[index].number);
      return;
    }
    if (playing) {
      await _player.pause();
    } else {
      unawaited(_player.play());
    }
  }

  Future<void> next() async {
    if (active && index + 1 < queue.length) await _player.seekToNext();
  }

  Future<void> previous() async {
    if (!active) return;
    if (position > const Duration(seconds: 4) || index == 0) {
      await _player.seek(Duration.zero);
    } else {
      await _player.seekToPrevious();
    }
  }

  Future<void> seekBy(Duration d) async {
    if (!active) return;
    var t = position + d;
    if (t < Duration.zero) t = Duration.zero;
    final total = duration;
    if (total != null && t > total) t = total;
    await _player.seek(t);
  }

  Future<void> seekTo(Duration t) async {
    if (active) await _player.seek(t);
  }

  Future<void> setSpeed(double v) async {
    speed = v;
    await _player.setSpeed(v);
    notifyListeners();
  }

  void startSleep(Duration d) {
    _sleepTicker?.cancel();
    sleepRemaining = d;
    notifyListeners();
    _sleepTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = (sleepRemaining ?? Duration.zero) - const Duration(seconds: 1);
      if (left <= Duration.zero) {
        cancelSleep();
        unawaited(_player.pause().catchError((Object _) {}));
      } else {
        sleepRemaining = left;
        notifyListeners();
      }
    });
  }

  void cancelSleep() {
    _sleepTicker?.cancel();
    _sleepTicker = null;
    sleepRemaining = null;
    notifyListeners();
  }
}
