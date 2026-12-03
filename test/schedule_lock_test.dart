import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_app/schedule_lock.dart';

void main() {
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('schedule_lock_test');
  });

  tearDown(() {
    if (dir.existsSync()) dir.deleteSync(recursive: true);
  });

  ScheduleLock lock({DateTime Function()? clock, Duration? waitFor}) => ScheduleLock(
        'test',
        dir,
        staleAfter: const Duration(minutes: 10),
        waitFor: waitFor ?? Duration.zero,
        clock: clock,
      );

  test('a second run cannot take the lock while the first holds it', () {
    final first = lock();
    final second = lock();

    final token = first.tryAcquire();

    expect(token, isNotNull);
    expect(second.tryAcquire(), isNull);
  });

  test('releasing with the holder token frees the lock', () {
    final a = lock();
    final token = a.tryAcquire()!;

    a.release(token);

    expect(lock().tryAcquire(), isNotNull);
  });

  test('releasing with another token leaves the lock in place', () {
    final a = lock();
    a.tryAcquire();

    lock().release('not-the-holder');

    expect(lock().tryAcquire(), isNull);
  });

  test('a lock older than the stale limit is taken over', () {
    final old = lock();
    final oldToken = old.tryAcquire();
    expect(oldToken, isNotNull);

    final later = lock(clock: () => DateTime.now().add(const Duration(hours: 1)));
    final newToken = later.tryAcquire();

    expect(newToken, isNotNull);
    expect(newToken, isNot(oldToken));
    // The run that died cannot remove the lock now held by the new run.
    old.release(oldToken!);
    expect(lock().tryAcquire(), isNull);
  });

  test('a fresh lock is not taken over', () {
    lock().tryAcquire();

    final soon = lock(clock: () => DateTime.now().add(const Duration(minutes: 5)));

    expect(soon.tryAcquire(), isNull);
  });

  test('run executes the body and then releases the lock', () async {
    var ran = false;
    final a = lock();

    final did = await a.run(() async {
      ran = true;
    });

    expect(did, isTrue);
    expect(ran, isTrue);
    expect(lock().tryAcquire(), isNotNull);
  });

  test('run does not execute the body while another run holds the lock', () async {
    lock().tryAcquire();
    var ran = false;

    final did = await lock().run(() async {
      ran = true;
    });

    expect(did, isFalse);
    expect(ran, isFalse);
  });

  test('run releases the lock even when the body fails', () async {
    final a = lock();

    await expectLater(
      a.run(() async => throw StateError('boom')),
      throwsA(isA<StateError>()),
    );

    expect(lock().tryAcquire(), isNotNull);
  });

  test('run waits for a lock that is released in time', () async {
    final holder = lock();
    final token = holder.tryAcquire()!;
    Future<void>.delayed(const Duration(milliseconds: 300), () => holder.release(token));
    var ran = false;

    final did = await lock(waitFor: const Duration(seconds: 5)).run(() async {
      ran = true;
    });

    expect(did, isTrue);
    expect(ran, isTrue);
  });
}
