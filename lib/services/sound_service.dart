import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

class SoundService {
  SoundService();

  static const String _alertAssetPath = 'sounds/novo_pedido.mp3';

  final AudioPlayer _player = AudioPlayer();
  final ValueNotifier<bool> enabled = ValueNotifier<bool>(false);

  Future<bool> enableAndTest() async {
    try {
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setVolume(1.0);
      await _player.stop();
      await _player.play(AssetSource(_alertAssetPath));
      enabled.value = true;
      return true;
    } catch (e) {
      debugPrint('Erro ao ativar audio: $e');
      return false;
    }
  }

  Future<void> playNewOrderAlert() async {
    if (!enabled.value) return;
    try {
      await _player.stop();
      await _player.play(AssetSource(_alertAssetPath));
    } catch (e) {
      debugPrint('Erro ao tocar alerta: $e');
    }
  }

  void dispose() {
    enabled.dispose();
    _player.dispose();
  }
}

