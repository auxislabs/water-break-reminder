import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:water_break_reminder/services/chime_service.dart';

class FakePlayer implements AudioPlayer {
  final calls = <String>[];
  Source? lastSource;
  double? lastVolume;

  @override
  Future<void> stop() async => calls.add('stop');

  @override
  Future<void> play(
    Source source, {
    double? volume,
    double? balance,
    AudioContext? ctx,
    Duration? position,
    PlayerMode? mode,
  }) async {
    calls.add('play');
    lastSource = source;
    lastVolume = volume;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  test(
    'play stops any current chime, then plays the bundled asset at the volume',
    () async {
      final player = FakePlayer();
      await ChimeService(player: player).play(0.3);
      expect(player.calls, ['stop', 'play']);
      expect((player.lastSource as AssetSource).path, 'sounds/chime.wav');
      expect(player.lastVolume, 0.3);
    },
  );

  test('play passes through full and zero volume', () async {
    final player = FakePlayer();
    final chime = ChimeService(player: player);
    await chime.play(1.0);
    expect(player.lastVolume, 1.0);
    await chime.play(0.0);
    expect(player.lastVolume, 0.0);
  });

  test('stop stops the player', () async {
    final player = FakePlayer();
    await ChimeService(player: player).stop();
    expect(player.calls, ['stop']);
  });
}
