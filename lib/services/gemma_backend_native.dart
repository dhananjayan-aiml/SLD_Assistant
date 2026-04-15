import 'dart:typed_data';

import 'package:flutter_gemma/flutter_gemma.dart';

typedef GemmaInstallProgressCallback = void Function(double progress);

class GemmaBackendSession {
  final InferenceModel _model;
  final dynamic _chat;
  final bool _supportImage;

  GemmaBackendSession(this._model, this._chat, this._supportImage);

  Future<String> generate(String prompt) async {
    await _chat.addQueryChunk(Message(text: prompt, isUser: true));
    final response = await _chat.generateChatResponse();
    return response.toString();
  }

  Future<String> generateWithImage({
    required String prompt,
    required Uint8List imageBytes,
  }) async {
    if (!_supportImage) {
      return generate('$prompt\n\n[Image input unavailable in this session.]');
    }

    await _chat.addQueryChunk(
      Message.withImage(text: prompt, imageBytes: imageBytes, isUser: true),
    );
    final response = await _chat.generateChatResponse();
    return response.toString();
  }

  Future<void> dispose() async {
    await _chat.close();
    await _model.close();
  }
}

class GemmaBackend {
  static Future<void> installFromAsset({required String assetPath}) async {
    await FlutterGemma.installModel(
      modelType: ModelType.gemmaIt,
      fileType: ModelFileType.task,
    ).fromAsset(assetPath).install();
  }

  static Future<bool> isModelInstalled({required String modelId}) async {
    return FlutterGemma.isModelInstalled(modelId);
  }

  static Future<void> installFromFile({required String path}) async {
    await FlutterGemma.installModel(
      modelType: ModelType.gemmaIt,
      fileType: ModelFileType.task,
    ).fromFile(path).install();
  }

  static Future<void> installFromNetwork({
    required String url,
    String? token,
    GemmaInstallProgressCallback? onProgress,
  }) async {
    final resolvedUrl = token == null || token.isEmpty
        ? url
        : '$url?download=1';

    var builder = FlutterGemma.installModel(
      modelType: ModelType.gemmaIt,
      fileType: ModelFileType.task,
    ).fromNetwork(resolvedUrl, token: token);

    if (onProgress != null) {
      builder = builder.withProgress(
        (progress) => onProgress((progress / 100.0).clamp(0.0, 1.0)),
      );
    }

    await builder.install();
  }

  static Future<GemmaBackendSession?> open({
    int maxTokens = 512,
    bool supportImage = true,
    int? maxNumImages,
  }) async {
    Object? cpuError;
    try {
      final model = await FlutterGemma.getActiveModel(
        maxTokens: maxTokens,
        preferredBackend: PreferredBackend.cpu,
        supportImage: supportImage,
      );
      final chat = await model.createChat(supportImage: supportImage);
      return GemmaBackendSession(model, chat, supportImage);
    } catch (error) {
      cpuError = error;
    }

    Object? gpuError;
    try {
      final model = await FlutterGemma.getActiveModel(
        maxTokens: maxTokens,
        preferredBackend: PreferredBackend.gpu,
        supportImage: supportImage,
      );
      final chat = await model.createChat(supportImage: supportImage);
      return GemmaBackendSession(model, chat, supportImage);
    } catch (error) {
      gpuError = error;
    }

    throw Exception(
      'Gemma open failed on CPU ($cpuError) and GPU ($gpuError).',
    );
  }
}
