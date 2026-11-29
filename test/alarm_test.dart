import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/alarm/alarm.dart';

void main() {
  test('ring payload round trip keeps the sound and snooze choice', () {
    final cfg = RingConfig(tone: 'file', uri: 'content://media/external/audio/media/7', toneName: 'نغمة', snoozeMin: 15);
    final back = RingInfo.parse(RingInfo(4501, 'قيام الليل', 'قم', cfg).encode())!;
    expect(back.id, 4501);
    expect(back.title, 'قيام الليل');
    expect(back.cfg.tone, 'file');
    expect(back.cfg.uri, cfg.uri);
    expect(back.cfg.snoozeMin, 15);
    expect(RingInfo.parse('/data/card.png'), isNull);
    expect(RingInfo.parse(null), isNull);
  });

  test('every tone has its own channel', () {
    expect(AlarmService.channelFor(RingConfig(tone: 'qiyam')), kRingQiyam);
    expect(AlarmService.channelFor(RingConfig()), kRingPhone);
    final a = AlarmService.channelFor(RingConfig(tone: 'file', uri: 'content://a/1'));
    final b = AlarmService.channelFor(RingConfig(tone: 'file', uri: 'content://a/2'));
    expect(a == b, isFalse);
    expect(a.startsWith('wq_alarm_f_'), isTrue);
    // a file tone without an address falls back to the phone tone
    expect(AlarmService.channelFor(RingConfig(tone: 'file')), kRingPhone);
  });

  test('reminders keep their ring choice when saved', () {
    final r = UserReminder(
        id: '1', title: 'موعد', whenMs: 1000, advanceMin: 60, ring: RingConfig(tone: 'qiyam', snoozeMin: 5));
    final back = UserReminder.fromJson(r.toJson());
    expect(back.title, 'موعد');
    expect(back.advanceMin, 60);
    expect(back.ring.tone, 'qiyam');
    expect(back.ring.snoozeMin, 5);
  });

  test('eye rest: every 45 minutes, only between 9 and 22', () {
    final slots = AlarmService.eyeSlots(DateTime(2026, 12, 1, 20, 50), count: 12);
    expect(slots.length, 12);
    for (final t in slots) {
      expect(t.hour >= 9 && t.hour < 22, isTrue, reason: '$t');
    }
    expect(slots.first, DateTime(2026, 12, 1, 21, 35));
    expect(slots[1], DateTime(2026, 12, 2, 9, 0));
    for (var i = 1; i < slots.length; i++) {
      expect(slots[i].isAfter(slots[i - 1]), isTrue);
    }
  });

  test('advance text', () {
    expect(AlarmService.adviceText(60), 'بعد ساعة');
    expect(AlarmService.adviceText(15), 'بعد ١٥ دقيقة');
    expect(AlarmService.adviceText(1440), 'بعد يوم');
  });
}
