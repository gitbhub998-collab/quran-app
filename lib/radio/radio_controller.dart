import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:just_audio_background/just_audio_background.dart';

import 'stations.dart';

enum RadioStatus { idle, loading, playing, paused, retrying, offline }

/// Owns the audio player and exposes simple state for the UI.
class RadioController extends ChangeNotifier {
  RadioController({AudioPlayer? player}) : _player = player ?? AudioPlayer() {
    _stateSub = _player.playerStateStream.listen(_onPlayerState);
    _errorSub = _player.errorStream.listen((_) => _scheduleRetry());
  }

  final AudioPlayer _player;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<PlayerException>? _errorSub;
  Timer? _retryTimer;
  Timer? _sleepTicker;
  Duration? _sleepRemaining;

  int _index = 0;
  int _attempt = 0;
  bool _wantPlaying = false;
  bool _disposed = false;
  bool _ownsPlayer = false;
  RadioStatus _status = RadioStatus.idle;
  double _volume = 1.0;

  /// One controller for the whole process. It is never disposed, so playback
  /// survives the screen or activity being closed or swiped away.
  static final RadioController shared = RadioController();

  /// file:// uri of the logo used as notification artwork (set at startup).
  static Uri? artUri;

  static const int _maxAttempts = 8;

  /// The one audio player of the app. The Quran reciters share it so there is a
  /// single media session and notification.
  AudioPlayer get player => _player;

  /// Called when the radio starts, so another audio source can step aside.
  static void Function()? onStart;

  /// Another source is taking the player: forget that the radio wants to play.
  void release() {
    _ownsPlayer = false;
    _wantPlaying = false;
    _retryTimer?.cancel();
    _set(RadioStatus.paused);
  }

  Station get station => kStations[_index];
  int get stationIndex => _index;
  RadioStatus get status => _status;
  double get volume => _volume;
  bool get isPlaying => _status == RadioStatus.playing;
  bool get isWanted => _wantPlaying;

  /// Time left before the sleep timer stops playback, or null when no timer runs.
  Duration? get sleepRemaining => _sleepRemaining;

  /// Stops playback after [d]. Replaces any timer that is already running.
  void startSleepTimer(Duration d) {
    _sleepTicker?.cancel();
    _sleepRemaining = d;
    notifyListeners();
    _sleepTicker = Timer.periodic(const Duration(seconds: 1), (t) {
      final left = (_sleepRemaining ?? Duration.zero) - const Duration(seconds: 1);
      if (left <= Duration.zero) {
        cancelSleepTimer();
        _stopFully();
      } else {
        _sleepRemaining = left;
        notifyListeners();
      }
    });
  }

  void cancelSleepTimer() {
    _sleepTicker?.cancel();
    _sleepTicker = null;
    _sleepRemaining = null;
    if (!_disposed) notifyListeners();
  }

  /// True when the user asked for playback (even while loading or retrying).
  bool get wantsPlaying => _wantPlaying;

  void _set(RadioStatus s) {
    if (_disposed || _status == s) return;
    _status = s;
    notifyListeners();
  }

  void _onPlayerState(PlayerState s) {
    if (!_wantPlaying) {
      if (s.processingState == ProcessingState.idle) _set(RadioStatus.idle);
      return;
    }
    switch (s.processingState) {
      case ProcessingState.loading:
      case ProcessingState.buffering:
        _set(RadioStatus.loading);
        break;
      case ProcessingState.ready:
        if (s.playing) {
          _attempt = 0;
          _set(RadioStatus.playing);
        } else {
          _set(RadioStatus.paused);
        }
        break;
      case ProcessingState.completed:
        // A live stream should never complete; treat it as a drop.
        _scheduleRetry();
        break;
      case ProcessingState.idle:
        break;
    }
  }

  Future<void> _load() async {
    final st = station;
    _ownsPlayer = true;
    _set(RadioStatus.loading);
    try {
      await _player.setAudioSource(
        AudioSource.uri(
          Uri.parse(st.url),
          tag: MediaItem(
            id: st.id,
            title: st.title.replaceAll('\n', ' '),
            artist: 'بث مباشر',
            artUri: artUri,
          ),
        ),
      );
      if (_wantPlaying) {
        unawaited(_player.play());
      } else {
        // Loaded only to keep the notification in step with the chosen station.
        _set(RadioStatus.paused);
      }
    } catch (_) {
      if (!_wantPlaying) _set(RadioStatus.paused);
      _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    if (_disposed || !_wantPlaying) return;
    if (_retryTimer?.isActive ?? false) return;
    if (_attempt >= _maxAttempts) {
      _wantPlaying = false;
      _set(RadioStatus.offline);
      return;
    }
    _attempt++;
    _set(RadioStatus.retrying);
    final seconds = (1 << (_attempt - 1)).clamp(1, 20);
    _retryTimer = Timer(Duration(seconds: seconds), () {
      if (_disposed || !_wantPlaying) return;
      _load();
    });
  }

  Future<void> play() async {
    onStart?.call();
    _wantPlaying = true;
    _attempt = 0;
    _retryTimer?.cancel();
    // Reload every time: a live stream must resume live, not from a stale buffer.
    await _load();
  }

  Future<void> pause() async {
    _wantPlaying = false;
    _retryTimer?.cancel();
    // pause (not stop) keeps the media session and its notification alive.
    await _player.pause();
    _set(RadioStatus.paused);
  }

  /// Used by the sleep timer: end playback and remove the notification.
  Future<void> _stopFully() async {
    _wantPlaying = false;
    _retryTimer?.cancel();
    try {
      await _player.stop();
    } catch (_) {
      // the sleep timer must still leave the app in a paused state
    }
    _set(RadioStatus.paused);
  }

  Future<void> toggle() => _wantPlaying ? pause() : play();

  Future<void> selectStation(int index) async {
    final i = index % kStations.length;
    final wasWanting = _wantPlaying;
    _index = i < 0 ? i + kStations.length : i;
    notifyListeners();
    if (wasWanting) {
      await play();
    } else if (_ownsPlayer) {
      // Paused with a notification showing: switch its title and artwork too.
      await _load();
    }
  }

  Future<void> next() => selectStation(_index + 1);
  Future<void> previous() => selectStation(_index - 1);

  Future<void> setVolume(double v) async {
    _volume = v.clamp(0.0, 1.0);
    await _player.setVolume(_volume);
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _retryTimer?.cancel();
    _sleepTicker?.cancel();
    _stateSub?.cancel();
    _errorSub?.cancel();
    _player.dispose();
    super.dispose();
  }
}
