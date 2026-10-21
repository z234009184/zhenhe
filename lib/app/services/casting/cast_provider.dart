import 'cast_models.dart';

abstract interface class CastProvider {
  CastProviderKind get kind;

  Future<void> startDiscovery(void Function(List<CastDevice>) onDevices);

  Future<void> stopDiscovery();

  Future<void> setMedia(CastDevice device, CastMediaRequest media);

  Future<void> play(CastDevice device);

  Future<void> pause(CastDevice device);

  Future<void> stop(CastDevice device);

  Future<void> seek(CastDevice device, Duration position);

  Future<CastPlaybackSnapshot> playback(CastDevice device);

  Future<void> dispose();
}
