import 'dart:typed_data';

typedef GemmaInstallProgressCallback = void Function(double progress);

class GemmaBackendSession {
  Future<String> generate(String prompt) async => '{}';
  Future<String> generateWithImage({
    required String prompt,
    required Uint8List imageBytes,
  }) async => '{}';
  Future<void> dispose() async {}
}

class GemmaBackend {
  static Future<void> installFromAsset({required String assetPath}) async {}

  static Future<bool> isModelInstalled({required String modelId}) async =>
      false;

  static Future<void> installFromFile({required String path}) async {}

  static Future<void> installFromNetwork({
    required String url,
    String? token,
    GemmaInstallProgressCallback? onProgress,
  }) async {}

  static Future<GemmaBackendSession?> open({
    int maxTokens = 512,
    bool supportImage = true,
    int? maxNumImages,
  }) async => null;
}
