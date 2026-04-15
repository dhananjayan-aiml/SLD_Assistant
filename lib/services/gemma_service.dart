import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../utils/prompt_helper.dart';
import '../services/knowledge_service.dart';
import '../services/screening_logic.dart';
import 'gemma_backend.dart';

class GemmaService {
  static const String modelDisplayName = 'Gemma 3n E2B IT';
  static const String modelFileName = 'gemma-3n-E2B-it-int4.litertlm';
  static const String alternateModelFileName = 'gemma-3n-E2B-it-int4.task';
  static const String bundledModelAssetPath =
      'assets/models/gemma-3n-E2B-it-int4.litertlm';
  static const String modelDownloadUrl =
      'https://huggingface.co/google/gemma-3n-E2B-it-litert-lm';
  static const String modelDownloadHost = 'Hugging Face (Google official repo)';
  static const List<String> legacyModelFileNames = ['gemma-3n.task'];
  static const List<String> managedModelFileNames = [
    modelFileName,
    alternateModelFileName,
    ...legacyModelFileNames,
  ];

  static final GemmaService _instance = GemmaService._internal();
  factory GemmaService() => _instance;
  GemmaService._internal();

  GemmaBackendSession? _session;
  bool _isModelLoaded = false;
  String? _lastError;
  Future<bool>? _initFuture;

  bool get isLoaded => _isModelLoaded;
  String? get lastError => _lastError;

  Future<void> installBundledModel() async {
    throw UnsupportedError(
      'Bundled Gemma install has been removed. Please pick the model file from device storage.',
    );
  }

  Future<String> getSupportDirectoryPath() async {
    if (kIsWeb) {
      return 'Web preview does not support local on-device model storage.';
    }
    final directory = await getApplicationSupportDirectory();
    return directory.path;
  }

  Future<bool> checkModelExists() async {
    if (kIsWeb) return false;
    for (final candidate in managedModelFileNames) {
      if (await GemmaBackend.isModelInstalled(modelId: candidate)) {
        return true;
      }
    }

    final installedPath = await _findManagedModelPath();
    if (installedPath == null) {
      return false;
    }

    await GemmaBackend.installFromFile(path: installedPath);
    final installedFileName = p.basename(installedPath);
    return GemmaBackend.isModelInstalled(modelId: installedFileName);
  }

  Future<void> downloadModelWithToken({
    required String token,
    GemmaInstallProgressCallback? onProgress,
  }) async {
    if (kIsWeb) {
      throw UnsupportedError('Direct Gemma download is not supported on web.');
    }

    if (token.trim().isEmpty) {
      throw ArgumentError(
        'A Hugging Face token is required to download this model.',
      );
    }

    await GemmaBackend.installFromNetwork(
      url: '$modelDownloadUrl/resolve/main/$modelFileName',
      token: token.trim(),
      onProgress: onProgress,
    );
  }

  Future<List<String>> discoverLocalModelCandidates() async {
    if (kIsWeb) return const [];

    final candidates = <String>{};
    final roots = <Directory>[];
    if (Platform.isAndroid) {
      roots.addAll([
        Directory('/sdcard/Download'),
        Directory('/sdcard/Downloads'),
        Directory('/storage/emulated/0/Download'),
        Directory('/storage/emulated/0/Downloads'),
      ]);
    } else {
      final userProfile = Platform.environment['USERPROFILE'];

      if (userProfile != null && userProfile.isNotEmpty) {
        roots.add(Directory('$userProfile\\Downloads'));
        roots.add(Directory('$userProfile\\Documents'));
        roots.add(Directory(userProfile));
      }
    }

    for (final root in roots) {
      if (!root.existsSync()) continue;

      try {
        await for (final entity in root.list(
          recursive: false,
          followLinks: false,
        )) {
          if (entity is! File) continue;
          final name = entity.uri.pathSegments.isEmpty
              ? ''
              : entity.uri.pathSegments.last;
          if (_isSupportedModelFile(name)) {
            candidates.add(entity.path);
          }
        }
      } catch (_) {
        // Ignore folders we cannot read and keep scanning others.
      }
    }

    return candidates.toList()..sort();
  }

  Future<String> importModelFromPath(String sourcePath) async {
    if (kIsWeb) {
      throw UnsupportedError('Local model import is not supported on web.');
    }

    final source = File(sourcePath);
    if (!await source.exists()) {
      throw FileSystemException('Model file not found.', sourcePath);
    }

    final fileName = source.uri.pathSegments.isEmpty
        ? source.path
        : source.uri.pathSegments.last;
    if (!_isSupportedModelFile(fileName)) {
      throw UnsupportedError(
        'Unsupported model file. Please choose ${GemmaService.modelFileName}, ${GemmaService.alternateModelFileName}, or a renamed Gemma 3n model file.',
      );
    }

    final targetDirectory = await getApplicationSupportDirectory();
    final normalized = fileName.toLowerCase();
    final targetFileName = normalized.endsWith('.litertlm')
        ? modelFileName
        : alternateModelFileName;
    final targetPath = p.join(targetDirectory.path, targetFileName);
    await source.copy(targetPath);

    await GemmaBackend.installFromFile(path: targetPath);
    return targetPath;
  }

  Future<bool> initModel() async {
    if (kIsWeb) return false;

    if (_isModelLoaded && _session != null) {
      return true;
    }

    if (_initFuture != null) {
      return _initFuture!;
    }

    _initFuture = _initModelInternal().whenComplete(() {
      _initFuture = null;
    });
    return _initFuture!;
  }

  Future<bool> _initModelInternal() async {
    await dispose();

    try {
      await _ensureInstalledModel();
      _session =
          await GemmaBackend.open(
            maxTokens: 512,
            supportImage: true,
            maxNumImages: 1,
          ).timeout(
            const Duration(seconds: 45),
            onTimeout: () {
              throw TimeoutException(
                'Gemma model initialization timed out after 45 seconds.',
              );
            },
          );
      _isModelLoaded = _session != null;
      _lastError = null;
      return _isModelLoaded;
    } catch (e) {
      if (kDebugMode) print('Error initializing Gemma: $e');
      if (_looksLikeMissingInstallationError(e)) {
        try {
          await _forceInstallManagedModel();
          _session =
              await GemmaBackend.open(
                maxTokens: 512,
                supportImage: true,
                maxNumImages: 1,
              ).timeout(
                const Duration(seconds: 45),
                onTimeout: () {
                  throw TimeoutException(
                    'Gemma model initialization timed out after 45 seconds.',
                  );
                },
              );
          _isModelLoaded = _session != null;
          _lastError = null;
          return _isModelLoaded;
        } catch (retryError) {
          if (kDebugMode) {
            print('Gemma retry after install failed: $retryError');
          }
          _session = null;
          _isModelLoaded = false;
          _lastError = retryError.toString();
          return false;
        }
      }
      _session = null;
      _isModelLoaded = false;
      _lastError = e.toString();
      return false;
    }
  }

  Future<void> _ensureInstalledModel() async {
    if (kIsWeb) return;

    for (final candidate in managedModelFileNames) {
      if (await GemmaBackend.isModelInstalled(modelId: candidate)) {
        return;
      }
    }

    await _forceInstallManagedModel();
  }

  Future<void> _forceInstallManagedModel() async {
    if (kIsWeb) return;

    final modelPath = await _findManagedModelPath();
    if (modelPath == null) return;

    await GemmaBackend.installFromFile(path: modelPath);
  }

  bool _looksLikeMissingInstallationError(Object error) {
    final message = error.toString().toLowerCase();
    return message.contains('no active inference model') ||
        message.contains('install model first') ||
        message.contains('bad state');
  }

  bool _isSupportedModelFile(String fileName) {
    final normalized = fileName.toLowerCase();
    if (managedModelFileNames
        .map((name) => name.toLowerCase())
        .contains(normalized)) {
      return true;
    }
    return normalized.contains('gemma') &&
        normalized.contains('3n') &&
        normalized.contains('e2b') &&
        normalized.contains('it');
  }

  Future<String> generateDynamicQuestion(
    String category,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    String? taskBlueprint,
    List<String> recentStimuli = const [],
  }) async {
    if (!_isModelLoaded || _session == null) return "{}";

    final clampedDifficulty = difficulty.clamp(1, 5).toInt();
    final prompt = PromptHelper.buildDynamicQuestionPrompt(
      category: category,
      difficulty: clampedDifficulty,
      age: age,
      grade: grade,
      performanceSummary: performanceSummary,
      taskBlueprint: taskBlueprint,
      recentStimuli: recentStimuli,
    );

    try {
      final result = await _session!.generate(prompt);
      return result;
    } catch (e) {
      if (kDebugMode) print('AI Question Gen Error: $e');
      return "{}";
    }
  }

  Future<String> analyzeReading(
    String targetText,
    String transcript, {
    int age = 8,
    String grade = '3',
    String? clinicalCues,
  }) async {
    // 1. RAG Retrieval
    final retrievedContext = await KnowledgeService().getTailoredContext(
      clinicalCues ?? "SLD",
    );

    // 2. Build Augmented Prompt
    final prompt = PromptHelper.buildReadingAnalysisPrompt(
      targetText: targetText,
      transcript: transcript,
      age: age,
      grade: grade,
      clinicalCues: clinicalCues,
      retrievedContext: retrievedContext,
    );

    // 3. Inference
    if (kIsWeb || !_isModelLoaded || _session == null) {
      final fallback = ScreeningLogic.buildDeterministicAiSummary(
        expected: targetText,
        actual: transcript,
        clinicalCues: clinicalCues ?? 'SLD',
        retrievedContext: retrievedContext,
      );
      return jsonEncode(fallback);
    }

    try {
      final result = await _session!.generate(prompt);
      final fallback = ScreeningLogic.buildDeterministicAiSummary(
        expected: targetText,
        actual: transcript,
        clinicalCues: clinicalCues ?? 'SLD',
        retrievedContext: retrievedContext,
      );
      return _normalizeAssessmentJson(result, fallback);
    } catch (e) {
      return jsonEncode({"error": "Inference failed: $e"});
    }
  }

  Future<String> analyzeMultimodalAssessment({
    required String expectedText,
    required String transcription,
    required Uint8List imageBytes,
    int age = 8,
    String grade = '3',
    String? clinicalCues,
    String modalityLabel = 'handwriting',
  }) async {
    final retrievedContext = await KnowledgeService().getTailoredContext(
      clinicalCues ?? modalityLabel,
    );

    final prompt = PromptHelper.buildMultimodalAssessmentPrompt(
      expectedText: expectedText,
      transcription: transcription,
      age: age,
      grade: grade,
      clinicalCues: clinicalCues,
      retrievedContext: retrievedContext,
      modalityLabel: modalityLabel,
    );

    if (kIsWeb || !_isModelLoaded || _session == null) {
      final fallback = ScreeningLogic.buildMultimodalDeterministicSummary(
        expected: expectedText,
        actual: transcription,
        clinicalCues: clinicalCues ?? modalityLabel,
        retrievedContext: retrievedContext,
        imageCaptured: true,
        modalityLabel: modalityLabel,
      );
      return jsonEncode(fallback);
    }

    try {
      final result = await _session!.generateWithImage(
        prompt: prompt,
        imageBytes: imageBytes,
      );
      final fallback = ScreeningLogic.buildMultimodalDeterministicSummary(
        expected: expectedText,
        actual: transcription,
        clinicalCues: clinicalCues ?? modalityLabel,
        retrievedContext: retrievedContext,
        imageCaptured: true,
        modalityLabel: modalityLabel,
      );
      return _normalizeAssessmentJson(result, fallback);
    } catch (e) {
      return jsonEncode({"error": "Multimodal inference failed: $e"});
    }
  }

  Future<void> dispose() async {
    await _session?.dispose();
    _session = null;
    _isModelLoaded = false;
  }

  Future<Map<String, dynamic>?> getManagedModelInfo() async {
    if (kIsWeb) {
      return null;
    }

    final modelPath = await _findManagedModelPath();
    if (modelPath == null) {
      return null;
    }

    final file = File(modelPath);
    if (!await file.exists()) {
      return null;
    }

    return {
      'path': modelPath,
      'sizeBytes': await file.length(),
      'fileName': p.basename(modelPath),
    };
  }

  Future<String?> _findManagedModelPath() async {
    if (kIsWeb) {
      return null;
    }

    final directory = await getApplicationSupportDirectory();
    final candidates = managedModelFileNames
        .map((name) => p.join(directory.path, name))
        .toList();

    for (final candidate in candidates) {
      if (await File(candidate).exists()) {
        return candidate;
      }
    }

    return null;
  }

  String _normalizeAssessmentJson(
    String rawResponse,
    Map<String, dynamic> fallback,
  ) {
    final parsed = _tryDecodeJsonMap(rawResponse);
    if (parsed == null) {
      return jsonEncode(fallback);
    }

    return jsonEncode(_mergeAssessmentPayload(parsed, fallback));
  }

  Map<String, dynamic>? _tryDecodeJsonMap(String rawResponse) {
    try {
      final payload = _extractJsonObject(rawResponse);
      if (payload == null) return null;
      final decoded = jsonDecode(payload);
      if (decoded is Map) {
        return Map<String, dynamic>.from(decoded);
      }
    } catch (_) {
      return null;
    }
    return null;
  }

  String? _extractJsonObject(String rawResponse) {
    final trimmed = rawResponse.trim();
    if (trimmed.isEmpty) return null;

    final directStart = trimmed.indexOf('{');
    final directEnd = trimmed.lastIndexOf('}');
    if (directStart >= 0 && directEnd > directStart) {
      return trimmed.substring(directStart, directEnd + 1);
    }

    return null;
  }

  Map<String, dynamic> _mergeAssessmentPayload(
    Map<String, dynamic> candidate,
    Map<String, dynamic> fallback,
  ) {
    final merged = <String, dynamic>{...fallback, ...candidate};

    merged['analysis'] = _mergeNestedMap(
      Map<String, dynamic>.from(fallback['analysis'] as Map),
      candidate['analysis'],
    );
    merged['scores'] = _mergeNestedMap(
      Map<String, dynamic>.from(fallback['scores'] as Map),
      candidate['scores'],
    );

    merged['qualitative_insight'] =
        _pickText(candidate['qualitative_insight'], fallback['qualitative_insight']);
    merged['recommendation'] =
        _pickText(candidate['recommendation'], fallback['recommendation']);
    merged['action_plan'] = _normalizeActionPlan(
      candidate['action_plan'] ?? candidate['next_steps'],
      fallback['action_plan'],
    );

    return merged;
  }

  Map<String, dynamic> _mergeNestedMap(
    Map<String, dynamic> fallback,
    dynamic candidate,
  ) {
    if (candidate is Map) {
      return <String, dynamic>{
        ...fallback,
        ...Map<String, dynamic>.from(candidate),
      };
    }
    return fallback;
  }

  String _pickText(dynamic candidate, dynamic fallback) {
    final candidateText = candidate?.toString().trim() ?? '';
    if (candidateText.isNotEmpty &&
        !candidateText.toLowerCase().contains('json error')) {
      return candidateText;
    }
    return fallback?.toString().trim() ?? '';
  }

  List<String> _normalizeActionPlan(dynamic candidate, dynamic fallback) {
    List<String> toList(dynamic value) {
      if (value is List) {
        return value
            .map((item) => item.toString().trim())
            .where((item) => item.isNotEmpty)
            .toList();
      }
      if (value is String && value.trim().isNotEmpty) {
        return [value.trim()];
      }
      return <String>[];
    }

    final candidateList = toList(candidate);
    if (candidateList.isNotEmpty) return candidateList;
    final fallbackList = toList(fallback);
    if (fallbackList.isNotEmpty) return fallbackList;
    return <String>[];
  }
}
