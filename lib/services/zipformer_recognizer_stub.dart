import 'dart:async';
import 'dart:typed_data';

class ZipformerRecognizer {
  Stream<String> get textStream => const Stream.empty();
  Future<bool> load(String modelPath, String tokensPath) async => false;
  void resetStream() {}
  void acceptPcm16(Uint8List pcm16Bytes) {}
  void dispose() {}
}
