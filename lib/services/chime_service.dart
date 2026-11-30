import 'package:audioplayers/audioplayers.dart';

class ChimeService {
  ChimeService({AudioPlayer? player}) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  Future<void> play(double volume) async {
    await _player.stop();
    await _player.play(AssetSource('sounds/chime.wav'), volume: volume);
  }

  Future<void> stop() => _player.stop();
}
