import 'package:PiliPlus/plugin/pl_player/in_app_pip_session.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loading or paused playback leaves the current overlay in place', () {
    final pip = InAppPipSession<Object>();
    final current = Object();
    final next = Object();
    pip.show(current);

    expect(pip.takeOver(next, playing: true, buffering: true), isFalse);
    expect(pip.takeOver(next, playing: false, buffering: false), isFalse);
    expect(pip.value, same(current));

    expect(pip.takeOver(next, playing: true, buffering: false), isTrue);
    expect(pip.value, isNull);
  });

  test(
    'resuming the overlay session preserves it until the route reclaims it',
    () {
      final pip = InAppPipSession<Object>();
      final current = Object();
      pip.show(current);

      expect(pip.takeOver(current, playing: true, buffering: false), isTrue);
      expect(pip.value, same(current));
      expect(pip.reclaim(Object()), isFalse);
      expect(pip.reclaim(current), isTrue);
      expect(pip.value, isNull);
    },
  );
}
