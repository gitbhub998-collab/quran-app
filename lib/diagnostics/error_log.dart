import 'dart:async';
import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// A small local log of recent app errors. It is stored only on this phone,
/// in the app's own folder. Nothing is sent anywhere: the user can copy or
/// share it from Settings when asking for help.
class ErrorLog {
  ErrorLog._();

  static const String fileName = 'error_log.txt';
  static const int _maxBytes = 120 * 1024;
  static const int _keepBytes = 60 * 1024;
  static const int _maxStackLines = 8;

  static File? _file;
  static Future<void> _queue = Future.value();

  /// Connects the Flutter and platform error hooks to this log. Call once,
  /// before the app starts.
  static void install() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      previous?.call(details);
      record(details.exception, details.stack, context: 'flutter');
    };
    PlatformDispatcher.instance.onError = (error, stack) {
      record(error, stack, context: 'platform');
      return true;
    };
  }

  /// Adds one error to the log. Never throws, so logging cannot cause a loop.
  static void record(Object error, StackTrace? stack, {String context = 'zone'}) {
    if (kDebugMode) debugPrint('[$context] $error');
    final stackLines = (stack?.toString() ?? '')
        .split('\n')
        .where((l) => l.trim().isNotEmpty)
        .take(_maxStackLines)
        .map((l) => '    $l')
        .join('\n');
    final entry = '${DateTime.now().toIso8601String()} [$context] ${_firstLine(error.toString())}\n'
        '${stackLines.isEmpty ? '' : '$stackLines\n'}';
    _queue = _queue.then((_) => _append(entry)).catchError((_) {});
  }

  /// The whole log as plain text, or an empty string when nothing was logged.
  static Future<String> readAll() async {
    await _queue;
    try {
      final f = await _logFile();
      if (!await f.exists()) return '';
      return await f.readAsString();
    } catch (_) {
      return '';
    }
  }

  /// Deletes the log.
  static Future<void> clear() async {
    await _queue;
    try {
      final f = await _logFile();
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static String _firstLine(String text) {
    final i = text.indexOf('\n');
    return i < 0 ? text : text.substring(0, i);
  }

  static Future<File> _logFile() async {
    final cached = _file;
    if (cached != null) return cached;
    final dir = await getApplicationSupportDirectory();
    final f = File('${dir.path}/$fileName');
    _file = f;
    return f;
  }

  static Future<void> _append(String entry) async {
    try {
      final f = await _logFile();
      await f.parent.create(recursive: true);
      await f.writeAsString(entry, mode: FileMode.append, flush: true);
      final size = await f.length();
      if (size > _maxBytes) {
        // Keep only the newest part of the log, starting at a whole line.
        final text = await f.readAsString();
        final cut = text.length - _keepBytes;
        final nl = cut > 0 ? text.indexOf('\n', cut) : -1;
        final kept = nl < 0 ? text : text.substring(nl + 1);
        await f.writeAsString(kept, flush: true);
      }
    } catch (_) {}
  }
}
