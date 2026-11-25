import 'package:flutter_test/flutter_test.dart';
import 'package:tindahantrack/core/storage/key_value_store.dart';
import 'package:tindahantrack/services/pin_service.dart';

import '../helpers/fakes.dart';

void main() {
  late InMemoryKeyValueStore store;
  late DateTime clock;
  late PinService pins;

  setUp(() {
    store = InMemoryKeyValueStore();
    clock = DateTime(2026, 11, 25, 9);
    pins = fastPinService(store, now: () => clock);
  });

  test('only 4 or 6 digit PINs are valid', () {
    expect(PinService.isValidPin('1234'), isTrue);
    expect(PinService.isValidPin('123456'), isTrue);
    expect(PinService.isValidPin('123'), isFalse);
    expect(PinService.isValidPin('12345'), isFalse);
    expect(PinService.isValidPin('12a4'), isFalse);
    expect(() => pins.setPin('12'), throwsArgumentError);
  });

  test('stores a hash, never the PIN itself', () async {
    await pins.setPin('4827');
    expect(await pins.hasPin(), isTrue);
    expect(await pins.pinLength(), 4);
    expect(store.values.values.any((v) => v == '4827'), isFalse);
    expect(await pins.isOfferDone(), isTrue);
  });

  test('correct PIN passes, wrong PIN counts down', () async {
    await pins.setPin('4827');
    expect(await pins.verify('4827'), isA<PinCorrect>());
    final wrong = await pins.verify('0000');
    expect(wrong, isA<PinWrong>());
    expect((wrong as PinWrong).triesLeftBeforeWait, 4);
  });

  test('5 wrong tries cause a 30 second wait, then it unlocks', () async {
    await pins.setPin('4827');
    for (var i = 0; i < 4; i++) {
      expect(await pins.verify('0000'), isA<PinWrong>());
    }
    final fifth = await pins.verify('0000');
    expect(fifth, isA<PinLockedOut>());

    // Even the right PIN is refused during the wait.
    clock = clock.add(const Duration(seconds: 10));
    expect(await pins.verify('4827'), isA<PinLockedOut>());

    clock = clock.add(const Duration(seconds: 21));
    expect(await pins.lockoutRemaining(), isNull);
    expect(await pins.verify('4827'), isA<PinCorrect>());
  });

  test('success resets the wrong-try count', () async {
    await pins.setPin('4827');
    for (var i = 0; i < 4; i++) {
      await pins.verify('0000');
    }
    await pins.verify('4827');
    final next = await pins.verify('0000') as PinWrong;
    expect(next.triesLeftBeforeWait, 4);
  });

  test('removePin clears the PIN but keeps the offer answered', () async {
    await pins.setPin('123456');
    await pins.removePin();
    expect(await pins.hasPin(), isFalse);
    expect(await pins.pinLength(), isNull);
    expect(await pins.isOfferDone(), isTrue);
    await pins.resetOffer();
    expect(await pins.isOfferDone(), isFalse);
  });
}
