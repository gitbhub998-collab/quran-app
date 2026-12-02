import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// A countdown to [target] (UTC) that ticks on its own every second. Only this
/// small part rebuilds each second; the screen around it rebuilds when the
/// minute changes or a prayer time passes (see [nextChangeAfter]).
class LiveCountdown extends StatefulWidget {
  const LiveCountdown({super.key, required this.target, required this.builder});

  final DateTime target;
  final Widget Function(int hh, int mm, int ss) builder;

  @override
  State<LiveCountdown> createState() => _LiveCountdownState();
}

class _LiveCountdownState extends State<LiveCountdown> {
  Timer? _tick;
  int _secs = 0;

  int _left() => math.max(0, widget.target.difference(DateTime.now().toUtc()).inSeconds);

  @override
  void initState() {
    super.initState();
    _secs = _left();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _secs = _left());
    });
  }

  @override
  void didUpdateWidget(LiveCountdown old) {
    super.didUpdateWidget(old);
    _secs = _left();
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final secs = _secs;
    return widget.builder(secs ~/ 3600, (secs % 3600) ~/ 60, secs % 60);
  }
}

/// The first moment after [now] at which something on a prayer screen changes:
/// the next prayer ([nextTime]) or any of the [times] (all UTC).
DateTime nextChangeAfter(DateTime now, Iterable<DateTime> times, DateTime nextTime) {
  final nowUtc = now.toUtc();
  var at = nextTime;
  for (final t in times) {
    if (t.isAfter(nowUtc) && t.isBefore(at)) at = t;
  }
  return at;
}
