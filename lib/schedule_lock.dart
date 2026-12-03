import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

/// Keeps two rebuilds of the same schedule from running at the same time.
///
/// The app and the background refresh run in separate isolates, so an
/// in-memory flag does not stop them from overlapping. The lock is a file that
/// only one creator can make (exclusive create), holding a unique token. A lock
/// file older than [staleAfter] was left by a run that died, so it is taken over.
class ScheduleLock {
  ScheduleLock(
    this.name,
    this.dir, {
    this.staleAfter = const Duration(minutes: 10),
    this.waitFor = const Duration(seconds: 90),
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// The lock for one scheduler, kept in the app's support folder.
  static Future<ScheduleLock> named(String name) async {
    final base = await getApplicationSupportDirectory();
    return ScheduleLock(name, base);
  }

  final String name;
  final Directory dir;
  final Duration staleAfter;
  final Duration waitFor;
  final DateTime Function() _clock;
  final Random _random = Random();

  static const Duration _poll = Duration(milliseconds: 250);

  File get _file => File('${dir.path}/schedule_$name.lock');

  /// Returns the token when the lock was taken, or null when another run holds it.
  String? tryAcquire() {
    final token = '${_clock().microsecondsSinceEpoch}-$pid-${_random.nextInt(1 << 30)}';
    final f = _file;
    if (!_create(f)) {
      if (!_isStale(f)) return null;
      _delete(f);
      if (!_create(f)) return null;
    }
    f.writeAsStringSync(token, flush: true);
    return token;
  }

  /// Removes the lock, but only when [token] is the one this run wrote.
  void release(String token) {
    final f = _file;
    try {
      if (f.existsSync() && f.readAsStringSync() == token) f.deleteSync();
    } on FileSystemException {
      // Already gone; nothing to release.
    }
  }

  /// Runs [body] while holding the lock. Returns false, without running it,
  /// when another run still holds the lock after [waitFor].
  Future<bool> run(Future<void> Function() body) async {
    String? token;
    final tries = waitFor.inMilliseconds ~/ _poll.inMilliseconds + 1;
    for (var i = 0; i < tries && token == null; i++) {
      token = tryAcquire();
      if (token == null) await Future<void>.delayed(_poll);
    }
    if (token == null) return false;
    try {
      await body();
    } finally {
      release(token);
    }
    return true;
  }

  bool _create(File f) {
    try {
      f.createSync(recursive: true, exclusive: true);
      return true;
    } on FileSystemException {
      return false;
    }
  }

  bool _isStale(File f) {
    try {
      return _clock().difference(f.statSync().modified) > staleAfter;
    } on FileSystemException {
      return true;
    }
  }

  void _delete(File f) {
    try {
      f.deleteSync();
    } on FileSystemException {
      // Another run may have removed it first; the create check decides.
    }
  }
}
