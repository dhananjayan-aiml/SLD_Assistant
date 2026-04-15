import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../screens/report_screen.dart';
import '../services/assessment_orchestrator.dart';
import '../services/assessment_service.dart';
import '../services/gemma_service.dart';
import '../services/question_service.dart';
import '../services/screening_logic.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';

class UnifiedAssessmentScreen extends StatefulWidget {
  final int userId;
  final Map<String, dynamic> user;

  const UnifiedAssessmentScreen({
    super.key,
    required this.userId,
    required this.user,
  });

  @override
  State<UnifiedAssessmentScreen> createState() =>
      _UnifiedAssessmentScreenState();
}

class _UnifiedAssessmentScreenState extends State<UnifiedAssessmentScreen> {
  final _orchestrator = AssessmentOrchestrator();
  final _questionService = QuestionService();
  final _speech = stt.SpeechToText();
  final _stopwatch = Stopwatch();
  Timer? _questionTimer;
  final TextEditingController _textController = TextEditingController();
  final TextEditingController _pseudowordController = TextEditingController();

  AssessmentItem? _currentItem;
  bool _isAnalyzing = false;
  bool _isListening = false;
  bool _timeExpired = false;
  int _remainingSeconds = 0;
  String _speechText = '';
  String _lastError = '';

  CameraController? _cameraController;
  Future<void>? _initializeControllerFuture;
  bool _isCameraReady = false;
  XFile? _handwritingImage;

  final Set<int> _attentionSelections = <int>{};
  final Map<String, String> _executiveAssignments = <String, String>{};
  int _selectedExecutiveCategoryIndex = 0;
  String _sequenceInput = '';
  bool _readingQuestionVisible = false;

  @override
  void initState() {
    super.initState();
    _initSpeech();
    _initCamera();
    _orchestrator.startSession(
      widget.userId,
      widget.user['age'] as int? ?? 8,
      widget.user['grade']?.toString() ?? '3',
    );
    _loadNextTask();
  }

  @override
  void dispose() {
    _questionTimer?.cancel();
    _cameraController?.dispose();
    _speech.stop();
    _textController.dispose();
    _pseudowordController.dispose();
    super.dispose();
  }

  Future<void> _initSpeech() async {
    try {
      await _speech.initialize(
        onStatus: (status) {
          if (!mounted) return;
          if (status == 'notListening' || status == 'done') {
            setState(() => _isListening = false);
          }
        },
        onError: (error) {
          if (!mounted) return;
          setState(() {
            _lastError = error.errorMsg;
            _isListening = false;
          });
        },
      );
    } catch (e) {
      _lastError = e.toString();
    }
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      _cameraController = CameraController(
        cameras.first,
        ResolutionPreset.medium,
        enableAudio: false,
      );
      _initializeControllerFuture = _cameraController!.initialize();
      await _initializeControllerFuture;
      if (mounted) {
        setState(() => _isCameraReady = true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isCameraReady = false);
      }
    }
  }

  Future<void> _startListening() async {
    if (_isListening) return;

    final available = await _speech.initialize();
    if (!available) {
      if (mounted) {
        setState(
          () =>
              _lastError = 'Speech recognition is unavailable on this device.',
        );
      }
      return;
    }

    setState(() {
      _isListening = true;
      _lastError = '';
    });

    await _speech.listen(
      onResult: (result) {
        if (!mounted) return;
        setState(() {
          _speechText = result.recognizedWords;
          if (result.finalResult) {
            _isListening = false;
          }
        });
      },
    );
  }

  Future<void> _stopListening() async {
    await _speech.stop();
    if (mounted) {
      setState(() => _isListening = false);
    }
  }

  Future<void> _takeHandwritingPicture() async {
    if (_cameraController == null || !_cameraController!.value.isInitialized) {
      return;
    }

    try {
      await _initializeControllerFuture;
      final image = await _cameraController!.takePicture();
      if (mounted) {
        setState(() => _handwritingImage = image);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not capture image: $e')));
    }
  }

  Future<void> _pickHandwritingImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: false,
      );
      final path = result?.files.single.path;
      if (path == null || path.isEmpty || !mounted) return;

      setState(() => _handwritingImage = XFile(path));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not pick image: $e')));
    }
  }

  Future<void> _loadNextTask() async {
    if (_orchestrator.isFinished()) {
      _finishAssessment();
      return;
    }

    final category = _orchestrator.getNextCategory();
    if (category == null) {
      _finishAssessment();
      return;
    }

    final difficulty = _orchestrator.getDifficultyForCategory(category);
    final performanceSummary = _buildPerformanceSummary(category);
    final recentStimuli = _orchestrator.currentSession?.recentStimuli[category] ??
        const <String>[];
    setState(() => _isAnalyzing = true);

    final item = await _questionService.generateDynamicQuestion(
      category,
      difficulty,
      age: _orchestrator.currentSession?.age ?? 8,
      grade: _orchestrator.currentSession?.grade ?? '3',
      performanceSummary: performanceSummary,
      recentStimuli: recentStimuli,
    );
    if (!mounted) return;

    _resetUiState();
    setState(() {
      _currentItem = item;
      _isAnalyzing = false;
    });
    _startQuestionTimer(item);
  }

  String _buildPerformanceSummary(AssessmentCategory category) {
    final session = _orchestrator.currentSession;
    if (session == null || session.completedItems.isEmpty) {
      return 'No prior responses in this session yet.';
    }

    final recent = session.completedItems
        .where((item) => item.category == category)
        .toList();
    final recentScore = recent.isEmpty
        ? null
        : session.categoryScores[category];
    final overall = session.categoryScores.isEmpty
        ? null
        : session.categoryScores.values.reduce((a, b) => a + b) /
            session.categoryScores.length;

    final parts = <String>[];
    if (recentScore != null) {
      parts.add(
        'Recent ${category.name} accuracy ${recentScore.toStringAsFixed(0)}%.',
      );
    }
    if (overall != null) {
      parts.add('Overall session average ${overall.toStringAsFixed(0)}%.');
    }
    if (recentScore != null && recentScore < 60) {
      parts.add('Use a slightly simpler but still fresh follow-up task.');
    } else if (recentScore != null && recentScore >= 85) {
      parts.add('Increase complexity and keep the stimulus varied.');
    } else {
      parts.add('Keep the task balanced and responsive.');
    }
    return parts.join(' ');
  }

  void _resetUiState() {
    _questionTimer?.cancel();
    _textController.clear();
    _pseudowordController.clear();
    _speechText = '';
    _lastError = '';
    _attentionSelections.clear();
    _executiveAssignments.clear();
    _selectedExecutiveCategoryIndex = 0;
    _sequenceInput = '';
    _readingQuestionVisible = false;
    _handwritingImage = null;
    _timeExpired = false;
    _remainingSeconds = 0;
    _stopwatch
      ..stop()
      ..reset();
  }

  void _startQuestionTimer(AssessmentItem item) {
    _questionTimer?.cancel();
    if (item.timeLimitSeconds <= 0) {
      setState(() {
        _remainingSeconds = 0;
        _timeExpired = false;
      });
      return;
    }

    setState(() {
      _remainingSeconds = item.timeLimitSeconds;
      _timeExpired = false;
    });

    _questionTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _currentItem == null) {
        timer.cancel();
        return;
      }

      if (_remainingSeconds <= 1) {
        timer.cancel();
        _handleTimeExpired();
        return;
      }

      setState(() => _remainingSeconds--);
    });
  }

  Future<void> _handleTimeExpired() async {
    if (!mounted || _currentItem == null || _isAnalyzing) return;
    _questionTimer?.cancel();
    setState(() {
      _timeExpired = true;
      _remainingSeconds = 0;
    });
    await _submitCurrentResponse(_buildTimedResponse(_currentItem!));
  }

  dynamic _buildTimedResponse(AssessmentItem item) {
    switch (item.category) {
      case AssessmentCategory.readingFluency:
        return _speechText.trim();
      case AssessmentCategory.pseudoword:
        return _pseudowordController.text.trim();
      case AssessmentCategory.visualDiscrimination:
      case AssessmentCategory.morphology:
      case AssessmentCategory.inference:
      case AssessmentCategory.emotional:
        return _textController.text.trim();
      case AssessmentCategory.ran:
        return _speechText.trim();
      case AssessmentCategory.workingMemory:
      case AssessmentCategory.multisensory:
        return _sequenceInput;
      case AssessmentCategory.handwriting:
        return {
          'imagePath': _handwritingImage?.path ?? '',
          'transcription': '',
        };
      case AssessmentCategory.attention:
        final data = item.content as Map<String, dynamic>;
        final target = data['target'].toString();
        final symbols = List<String>.from(data['symbols'] as List);
        final totalTargets = symbols.where((symbol) => symbol == target).length;
        final hits = _attentionSelections
            .where((index) => symbols[index] == target)
            .length;
        final falsePositives = _attentionSelections
            .where((index) => symbols[index] != target)
            .length;
        return {
          'selectedIndexes': _attentionSelections.toList(),
          'hits': hits,
          'falsePositives': falsePositives,
          'totalTargets': totalTargets,
        };
      case AssessmentCategory.executiveFunction:
        return Map<String, String>.from(_executiveAssignments);
    }
  }

  Future<void> _submitCurrentResponse(dynamic value) async {
    if (_currentItem == null || _isAnalyzing) return;

    _questionTimer?.cancel();
    setState(() => _isAnalyzing = true);
    final item = _currentItem!;
    final aiResult = await _buildAiResult(item, value);
    final score = item.category == AssessmentCategory.handwriting
        ? _scoreFromAiResult(aiResult)
        : _scoreItem(item, value);

    await AssessmentService().saveResult(
      userId: widget.userId,
      moduleType: item.category.name,
      accuracy: score,
      fluency: item.category == AssessmentCategory.ran
          ? _stopwatch.elapsedMilliseconds / 1000.0
          : 0.0,
      errorsJson: jsonEncode({
        'prompt': item.prompt,
        'item_id': item.id,
        'expected': item.expectedOutput,
        'user_response': value,
        'ai_result': aiResult,
      }),
    );

    _orchestrator.reportResult(item, score);
    await _loadNextTask();
  }

  double _scoreItem(AssessmentItem item, dynamic value) {
    switch (item.category) {
      case AssessmentCategory.readingFluency:
      case AssessmentCategory.pseudoword:
        return ScreeningLogic.calculateAccuracy(
          item.expectedOutput.toString(),
          value.toString(),
        );
      case AssessmentCategory.ran:
        return ScreeningLogic.calculateRanAccuracy(
          item.expectedOutput.toString(),
          value.toString(),
        );
      case AssessmentCategory.morphology:
      case AssessmentCategory.workingMemory:
      case AssessmentCategory.multisensory:
        return ScreeningLogic.calculateAccuracy(
          item.expectedOutput.toString(),
          value.toString(),
        );
      case AssessmentCategory.visualDiscrimination:
      case AssessmentCategory.inference:
        return value.toString() == item.expectedOutput.toString() ? 100.0 : 0.0;
      case AssessmentCategory.attention:
        final response = value as Map<String, dynamic>;
        final hits = response['hits'] as int? ?? 0;
        final falsePositives = response['falsePositives'] as int? ?? 0;
        final totalTargets = response['totalTargets'] as int? ?? 1;
        final netHits = (hits - falsePositives).clamp(0, totalTargets);
        return totalTargets == 0 ? 0.0 : (netHits / totalTargets) * 100;
      case AssessmentCategory.executiveFunction:
        final assignments = value as Map<String, String>;
        final content = item.content as Map<String, dynamic>;
        final correctAssignments = Map<String, dynamic>.from(
          content['correctAssignments'] as Map,
        );
        final total = correctAssignments.length;
        int correct = 0;
        correctAssignments.forEach((key, expectedCategory) {
          if (assignments[key] == expectedCategory) {
            correct++;
          }
        });
        return total == 0 ? 0.0 : (correct / total) * 100;
      case AssessmentCategory.handwriting:
        return 0.0;
      case AssessmentCategory.emotional:
        return 100.0;
    }
  }

  double _scoreFromAiResult(Map<String, dynamic> aiResult) {
    final scores = aiResult['scores'];
    if (scores is Map<String, dynamic>) {
      final value = scores['accuracy_percentage'];
      if (value is num) return value.toDouble();
      return double.tryParse(value?.toString() ?? '') ?? 0.0;
    }
    return 0.0;
  }

  Future<Map<String, dynamic>> _buildAiResult(
    AssessmentItem item,
    dynamic value,
  ) async {
    switch (item.category) {
      case AssessmentCategory.readingFluency:
      case AssessmentCategory.pseudoword:
        final transcript = value.toString();
        final aiJson = await GemmaService().analyzeReading(
          item.expectedOutput.toString(),
          transcript,
          age: _orchestrator.currentSession?.age ?? 8,
          grade: _orchestrator.currentSession?.grade ?? '3',
          clinicalCues: item.category == AssessmentCategory.pseudoword
              ? 'Phonetic decoding of nonsense words'
              : 'Reading comprehension response after passage review',
        );
        try {
          return jsonDecode(aiJson) as Map<String, dynamic>;
        } catch (_) {
          return ScreeningLogic.buildDeterministicAiSummary(
            expected: item.expectedOutput.toString(),
            actual: transcript,
            clinicalCues: item.category == AssessmentCategory.pseudoword
                ? 'Phonetic decoding of nonsense words'
                : 'Reading comprehension response after passage review',
            retrievedContext: '',
          );
        }
      case AssessmentCategory.handwriting:
        final transcript = '';
        final handwritingImage = _handwritingImage;
        if (handwritingImage != null) {
          final imageBytes = await handwritingImage.readAsBytes();
          final aiJson = await GemmaService().analyzeMultimodalAssessment(
            expectedText: item.expectedOutput.toString(),
            transcription: transcript,
            imageBytes: imageBytes,
            age: _orchestrator.currentSession?.age ?? 8,
            grade: _orchestrator.currentSession?.grade ?? '3',
            clinicalCues: 'Handwriting formation, spacing, and legibility',
            modalityLabel: 'handwriting',
          );
          try {
            return jsonDecode(aiJson) as Map<String, dynamic>;
          } catch (_) {
            return ScreeningLogic.buildMultimodalDeterministicSummary(
              expected: item.expectedOutput.toString(),
              actual: transcript,
              clinicalCues: 'Handwriting formation and visual legibility',
              retrievedContext: '',
              imageCaptured: true,
              modalityLabel: 'handwriting',
            );
          }
        }
        final aiJson = await GemmaService().analyzeReading(
          item.expectedOutput.toString(),
          transcript,
          age: _orchestrator.currentSession?.age ?? 8,
          grade: _orchestrator.currentSession?.grade ?? '3',
          clinicalCues: 'Handwriting formation and visual legibility',
        );
        try {
          return jsonDecode(aiJson) as Map<String, dynamic>;
        } catch (_) {
          return ScreeningLogic.buildDeterministicAiSummary(
            expected: item.expectedOutput.toString(),
            actual: transcript,
            clinicalCues: 'Handwriting formation and visual legibility',
            retrievedContext: '',
          );
        }
      default:
        final score = _scoreItem(item, value);
        return {
          'qualitative_insight': score >= 80
              ? 'The learner completed this module with stable performance.'
              : 'The learner showed difficulty on this task and may need follow-up practice.',
          'analysis': {
            'reasoning':
                'This module was scored directly from the captured interaction data without a generative model dependency.',
          },
          'scores': {
            'accuracy_percentage': double.parse(score.toStringAsFixed(2)),
            'risk_level': score >= 80
                ? 'Low'
                : score >= 50
                ? 'Medium'
                : 'High',
          },
        };
    }
  }

  void _finishAssessment() {
    Navigator.pushReplacement(
      context,
      buildStandardRoute(
        ReportScreen(userId: widget.userId, user: widget.user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentItem == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Clinical Screening'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              child: Text(
                'Progress: ${(_orchestrator.getProgress() * 100).toInt()}%',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  LinearProgressIndicator(
                    value: _orchestrator.getProgress(),
                    backgroundColor: Colors.grey[200],
                    color: AppTheme.accentBlue,
                  ),
                  const SizedBox(height: 24),
                  _buildAssessmentUi(),
                ],
              ),
            ),
            if (_currentItem != null && _currentItem!.timeLimitSeconds > 0)
              Positioned(
                top: 10,
                left: 16,
                right: 16,
                child: _FloatingTimerBar(
                  item: _currentItem!,
                  remainingSeconds: _remainingSeconds,
                  timeExpired: _timeExpired,
                ),
              ),
            if (_isAnalyzing) const _AnalyzingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildAssessmentUi() {
    final item = _currentItem!;
    final accent = _accentForCategory(item.category);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildQuestHeader(item),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                accent.withValues(alpha: 0.03),
              ],
            ),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: accent.withValues(alpha: 0.12)),
            boxShadow: [
              BoxShadow(
                color: accent.withValues(alpha: 0.08),
                blurRadius: 18,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: switch (item.category) {
            AssessmentCategory.readingFluency => _buildSpeechUi(item),
            AssessmentCategory.pseudoword => _buildPseudowordUi(item),
            AssessmentCategory.visualDiscrimination => _buildChoiceUi(item),
            AssessmentCategory.ran => _buildRanUi(item),
            AssessmentCategory.morphology => _buildTextUi(item),
            AssessmentCategory.workingMemory => _buildMemoryUi(item),
            AssessmentCategory.handwriting => _buildHandwritingUi(item),
            AssessmentCategory.attention => _buildAttentionUi(item),
            AssessmentCategory.executiveFunction => _buildExecutiveUi(item),
            AssessmentCategory.inference => _buildInferenceUi(item),
            AssessmentCategory.multisensory => _buildMultisensoryUi(item),
            AssessmentCategory.emotional => _buildEmotionalUi(item),
          },
        ),
      ],
    );
  }

  Widget _buildQuestHeader(AssessmentItem item) {
    final accent = _accentForCategory(item.category);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            accent.withValues(alpha: 0.12),
            Colors.white,
          ],
        ),
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: accent.withValues(alpha: 0.12)),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.08),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              item.missionTitle.isEmpty ? 'Adaptive task' : item.missionTitle,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: accent,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Container(
            height: 6,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  accent.withValues(alpha: 0.95),
                  AppTheme.accentGreen.withValues(alpha: 0.85),
                ],
              ),
              borderRadius: BorderRadius.circular(999),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            item.prompt,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          if (item.hint.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Text(
                'Hint: ${item.hint}',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildSpeechUi(AssessmentItem item) {
    final content = item.content is Map
        ? Map<String, dynamic>.from(item.content as Map)
        : <String, dynamic>{};
    final passage = content['passage']?.toString() ?? item.content.toString();
    final question =
        content['question']?.toString() ?? 'Answer the question aloud.';
    final showQuestion = _readingQuestionVisible;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF123A92),
                Color(0xFF2460DD),
                Color(0xFF0E72A5),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Passage first, question second',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                item.prompt,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (!showQuestion)
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Passage',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppTheme.accentBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  passage,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.darkText,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: () => setState(() {
                    _readingQuestionVisible = true;
                    _speechText = '';
                    _isListening = false;
                  }),
                  icon: const Icon(Icons.question_answer_rounded),
                  label: const Text('I am ready for the question'),
                ),
              ],
            ),
          ),
        if (showQuestion) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.accentBlue.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.accentBlue.withValues(alpha: 0.12)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Question',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppTheme.accentBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  question,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: 22,
                    height: 1.15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: _isListening
                  ? Colors.red.withValues(alpha: 0.06)
                  : AppTheme.accentBlue.withValues(alpha: 0.06),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: _isListening
                    ? Colors.red.withValues(alpha: 0.16)
                    : AppTheme.accentBlue.withValues(alpha: 0.12),
              ),
            ),
            child: Column(
              children: [
                SizedBox(
                  width: 92,
                  height: 92,
                  child: FloatingActionButton(
                    heroTag: 'speechFab',
                    onPressed: _isListening ? _stopListening : _startListening,
                    backgroundColor: _isListening
                        ? Colors.red
                        : AppTheme.accentBlue,
                    child: Icon(
                      _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 34,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  _isListening ? 'Listening...' : 'Tap to answer',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'No typing needed. The spoken response is captured automatically.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
          if (_lastError.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(_lastError, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Spoken response',
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    color: AppTheme.accentBlue,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  _speechText.isEmpty
                      ? 'The spoken response will appear here.'
                      : _speechText,
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.45,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _speechText.trim().isEmpty || _isListening
                  ? null
                  : () => _submitCurrentResponse(_speechText.trim()),
              icon: const Icon(Icons.analytics_rounded),
              label: const Text('Analyse answer'),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPseudowordUi(AssessmentItem item) {
    final content = item.content as Map<String, dynamic>;
    final word = content['word'].toString();
    final choices = List<String>.from(content['choices'] as List);

    return Column(
      children: [
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.accentBlue.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.accentBlue.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            children: [
              Text(
                'Alien word',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: AppTheme.accentBlue,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                word,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 3,
                  color: AppTheme.accentBlue,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Text(
            'Build the word by tapping the sound chunks in order. No speech recognition needed.',
            textAlign: TextAlign.center,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
          ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: choices.map((choice) {
            return ActionChip(
              label: Text(choice),
              onPressed: () =>
                  setState(() => _pseudowordController.text += choice),
            );
          }).toList(),
        ),
        const SizedBox(height: 18),
        TextField(
          controller: _pseudowordController,
          minLines: 2,
          maxLines: 4,
          decoration: const InputDecoration(
            labelText: 'Built word',
            hintText: 'Tap the chunks above to build the answer',
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            TextButton(
              onPressed: () => setState(() => _pseudowordController.clear()),
              child: const Text('Clear'),
            ),
            const Spacer(),
            ElevatedButton(
              onPressed: () {
                final response = _pseudowordController.text.trim();
                if (response.isEmpty) return;
                _submitCurrentResponse(response);
              },
              child: const Text('Submit Word'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildChoiceUi(AssessmentItem item) {
    final content = item.content as Map<String, dynamic>;
    final options = List<String>.from(content['options'] as List);

    return Column(
      children: [
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 32),
        Text(
          content['target'].toString(),
          style: const TextStyle(fontSize: 96, color: AppTheme.accentBlue),
        ),
        const SizedBox(height: 32),
        Wrap(
          spacing: 16,
          runSpacing: 16,
          children: options.map((option) {
            return ElevatedButton(
              onPressed: () => _submitCurrentResponse(option),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(90, 90),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Text(option, style: const TextStyle(fontSize: 28)),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildRanUi(AssessmentItem item) {
    final entries = List<String>.from(item.content as List);
    if (!_stopwatch.isRunning) {
      _stopwatch.start();
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Text(
            item.prompt,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          'Timer: ${(_stopwatch.elapsedMilliseconds / 1000.0).toStringAsFixed(1)} seconds',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: AppTheme.accentBlue,
                fontWeight: FontWeight.w700,
              ),
        ),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: entries.map(_buildRanTile).toList(),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppTheme.accentBlue.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: AppTheme.accentBlue.withValues(alpha: 0.12),
            ),
          ),
          child: Column(
            children: [
              Text(
                'Recite aloud',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppTheme.accentBlue,
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                'Tap the microphone and say the sequence out loud. No typing is needed.',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Colors.grey.shade700,
                    ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: _isListening ? _stopListening : _startListening,
            icon: Icon(_isListening ? Icons.stop_rounded : Icons.mic_rounded),
            label: Text(_isListening ? 'Stop and analyse' : 'Tap to recite'),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _speechText.trim().isEmpty || _isListening
                ? null
                : () {
                    _stopwatch.stop();
                    _submitCurrentResponse(_speechText.trim());
                  },
            child: const Text('Analyse speech'),
          ),
        ),
      ],
    );
  }

  Widget _buildTextUi(AssessmentItem item) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 12),
        Text(item.content.toString(), style: const TextStyle(fontSize: 22)),
        const SizedBox(height: 20),
        TextField(
          controller: _textController,
          decoration: const InputDecoration(
            hintText: 'Type the answer',
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () {
              final response = _textController.text.trim();
              if (response.isNotEmpty) {
                _submitCurrentResponse(response);
              }
            },
            child: const Text('Submit Answer'),
          ),
        ),
      ],
    );
  }

  Widget _buildMemoryUi(AssessmentItem item) {
    final sequenceText = item.content.toString();

    return Column(
      children: [
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 24),
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.blue.withValues(alpha: 0.2)),
          ),
          child: Column(
            children: [
              const Icon(Icons.memory, size: 48, color: Colors.blue),
              const SizedBox(height: 12),
              Text(
                sequenceText,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 4,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text(
          _sequenceInput,
          style: const TextStyle(
            fontSize: 36,
            fontWeight: FontWeight.bold,
            letterSpacing: 8,
          ),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: List.generate(10, (index) {
            final number = (index + 1) % 10;
            return InkWell(
              onTap: () => setState(() => _sequenceInput += number.toString()),
              borderRadius: BorderRadius.circular(30),
              child: Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Center(
                  child: Text(
                    number.toString(),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        const SizedBox(height: 24),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => setState(() => _sequenceInput = ''),
              child: const Text('Clear'),
            ),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: _sequenceInput.isEmpty
                  ? null
                  : () => _submitCurrentResponse(_sequenceInput),
              child: const Text('Submit'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildHandwritingUi(AssessmentItem item) {
    final hasImage = _handwritingImage != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF102A5C),
                Color(0xFF2F6BFF),
                Color(0xFF0E72A5),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.prompt,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Capture or pick the page and the app will analyse the handwriting directly from the image.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppTheme.accentBlue.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(18),
          ),
          child: Text(
            'Multimodal mode: image capture + direct analysis',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.accentBlue,
              fontWeight: FontWeight.w700,
            ),
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: 12),
        Text(
          item.content.toString(),
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: AppTheme.accentBlue,
          ),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 18),
        Container(
          height: 280,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.accentBlue.withValues(alpha: 0.16)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: hasImage
                ? (kIsWeb
                      ? const Center(
                          child: Icon(
                            Icons.image,
                            size: 96,
                            color: AppTheme.accentBlue,
                          ),
                        )
                      : Image.file(
                          File(_handwritingImage!.path),
                          fit: BoxFit.cover,
                        ))
                : (_isCameraReady
                      ? FutureBuilder<void>(
                          future: _initializeControllerFuture,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.done) {
                              return CameraPreview(_cameraController!);
                            }
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          },
                        )
                      : Container(
                          color: const Color(0xFFF7FAFF),
                          child: const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Camera not available. Pick an image from the phone instead.',
                                style: TextStyle(color: AppTheme.darkText),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        )),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          alignment: WrapAlignment.center,
          children: [
            ElevatedButton.icon(
              onPressed: _isCameraReady ? _takeHandwritingPicture : null,
              icon: const Icon(Icons.camera_alt),
              label: const Text('Capture'),
            ),
            OutlinedButton.icon(
              onPressed: _pickHandwritingImage,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Pick Image'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            onPressed: hasImage && !_isAnalyzing
                ? () => _submitCurrentResponse({
                    'imagePath': _handwritingImage!.path,
                  })
                : null,
            icon: const Icon(Icons.analytics_rounded),
            label: Text(_isAnalyzing ? 'Analyzing...' : 'Analyse handwriting'),
          ),
        ),
      ],
    );
  }

  Widget _buildAttentionUi(AssessmentItem item) {
    final data = item.content as Map<String, dynamic>;
    final target = data['target'].toString();
    final symbols = List<String>.from(data['symbols'] as List);
    final totalTargets = symbols.where((symbol) => symbol == target).length;

    return Column(
      children: [
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.red[50],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            'Tap every $target you can find',
            style: TextStyle(
              color: Colors.red[900],
              fontWeight: FontWeight.bold,
              fontSize: 20,
            ),
          ),
        ),
        const SizedBox(height: 24),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 6,
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
          ),
          itemCount: symbols.length,
          itemBuilder: (context, index) {
            final selected = _attentionSelections.contains(index);
            return InkWell(
              onTap: () {
                setState(() {
                  if (selected) {
                    _attentionSelections.remove(index);
                  } else {
                    _attentionSelections.add(index);
                  }
                });
              },
              child: Container(
                decoration: BoxDecoration(
                  color: selected
                      ? AppTheme.accentBlue.withValues(alpha: 0.12)
                      : Colors.white,
                  border: Border.all(
                    color: selected
                        ? AppTheme.accentBlue
                        : Colors.grey.shade300,
                    width: selected ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    symbols[index],
                    style: const TextStyle(fontSize: 24),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _attentionSelections.isEmpty
                ? null
                : () {
                    final hits = _attentionSelections
                        .where((index) => symbols[index] == target)
                        .length;
                    final falsePositives = _attentionSelections
                        .where((index) => symbols[index] != target)
                        .length;
                    _submitCurrentResponse({
                      'selectedIndexes': _attentionSelections.toList(),
                      'hits': hits,
                      'falsePositives': falsePositives,
                      'totalTargets': totalTargets,
                    });
                  },
            child: const Text('Submit Attention Task'),
          ),
        ),
      ],
    );
  }

  Widget _buildExecutiveUi(AssessmentItem item) {
    final content = item.content as Map<String, dynamic>;
    final items = List<String>.from(content['items'] as List);
    final categories = List<String>.from(content['categories'] as List);
    final activeCategory = categories[_selectedExecutiveCategoryIndex];

    return Column(
      children: [
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 20),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: List.generate(categories.length, (index) {
            final selected = _selectedExecutiveCategoryIndex == index;
            return ChoiceChip(
              label: Text(categories[index]),
              selected: selected,
              onSelected: (_) =>
                  setState(() => _selectedExecutiveCategoryIndex = index),
            );
          }),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: items.map((entry) {
            final assigned = _executiveAssignments[entry];
            return InkWell(
              onTap: () =>
                  setState(() => _executiveAssignments[entry] = activeCategory),
              borderRadius: BorderRadius.circular(18),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: AppTheme.accentBlue.withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      entry,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      assigned ?? 'Unassigned',
                      style: TextStyle(
                        color: assigned == null
                            ? Colors.grey
                            : AppTheme.accentBlue,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _executiveAssignments.length == items.length
                ? () => _submitCurrentResponse(
                    Map<String, String>.from(_executiveAssignments),
                  )
                : null,
            child: const Text('Submit Sorting'),
          ),
        ),
      ],
    );
  }

  Widget _buildInferenceUi(AssessmentItem item) {
    final content = item.content as Map<String, dynamic>;
    final options = List<String>.from(content['options'] as List);

    return Column(
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text(
              content['passage'].toString(),
              style: const TextStyle(height: 1.5),
            ),
          ),
        ),
        const SizedBox(height: 24),
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 16),
        ...options.map((option) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => _submitCurrentResponse(option),
                child: Text(option),
              ),
            ),
          );
        }),
      ],
    );
  }

  Widget _buildMultisensoryUi(AssessmentItem item) {
    final pattern = List<String>.from(item.content as List);
    final choices = <String>{...pattern}.toList();

    return Column(
      children: [
        Text(item.prompt, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 24),
        Wrap(
          spacing: 8,
          children: pattern
              .map((entry) => Text(entry, style: const TextStyle(fontSize: 36)))
              .toList(),
        ),
        const SizedBox(height: 24),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: choices.map((entry) {
            return ChoiceChip(
              label: Text(entry, style: const TextStyle(fontSize: 24)),
              selected: false,
              onSelected: (_) => setState(() => _sequenceInput += entry),
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        Text('Your sequence: $_sequenceInput'),
        const SizedBox(height: 20),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextButton(
              onPressed: () => setState(() => _sequenceInput = ''),
              child: const Text('Clear'),
            ),
            const SizedBox(width: 16),
            ElevatedButton(
              onPressed: _sequenceInput.isEmpty
                  ? null
                  : () => _submitCurrentResponse(_sequenceInput),
              child: const Text('Submit'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildEmotionalUi(AssessmentItem item) {
    final sentiments = List<String>.from(item.content as List);
    final emojis = ['😊', '🧐', '😴', '😤', '😵‍💫'];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Text(
            item.prompt,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, constraints) {
            final isCompact = constraints.maxWidth < 420;
            final columns = isCompact ? 2 : 3;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: isCompact ? 1.08 : 1.0,
              ),
              itemCount: sentiments.length,
              itemBuilder: (context, index) {
                return InkWell(
                  borderRadius: BorderRadius.circular(22),
                  onTap: () => _submitCurrentResponse(sentiments[index]),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white,
                          AppTheme.accentBlue.withValues(alpha: 0.05),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          emojis[index % emojis.length],
                          style: const TextStyle(fontSize: 34),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          sentiments[index],
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Widget _buildRanTile(String value) {
    if (value.startsWith('#')) {
      return Container(
        width: 68,
        height: 68,
        decoration: BoxDecoration(
          color: Color(int.parse(value.replaceFirst('#', '0xFF'))),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
      );
    }

    return Container(
      width: 68,
      height: 68,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Center(
        child: Text(
          value,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

class _FloatingTimerBar extends StatelessWidget {
  final AssessmentItem item;
  final int remainingSeconds;
  final bool timeExpired;

  const _FloatingTimerBar({
    required this.item,
    required this.remainingSeconds,
    required this.timeExpired,
  });

  @override
  Widget build(BuildContext context) {
    final accent = _accentForCategory(item.category);
    final label = item.timeLimitSeconds > 0
        ? (timeExpired ? 'Time up' : '$remainingSeconds s left')
        : 'No timer';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.95),
            accent.withValues(alpha: 0.78),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Icon(Icons.timer_rounded, color: Colors.white, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              item.missionTitle.isEmpty ? 'Adaptive task' : item.missionTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

Color _accentForCategory(AssessmentCategory category) {
  switch (category) {
    case AssessmentCategory.readingFluency:
    case AssessmentCategory.inference:
      return AppTheme.accentBlue;
    case AssessmentCategory.pseudoword:
    case AssessmentCategory.executiveFunction:
      return Colors.deepPurple;
    case AssessmentCategory.visualDiscrimination:
    case AssessmentCategory.handwriting:
      return Colors.orange;
    case AssessmentCategory.ran:
      return Colors.teal;
    case AssessmentCategory.morphology:
    case AssessmentCategory.workingMemory:
      return AppTheme.accentGreen;
    case AssessmentCategory.attention:
      return Colors.redAccent;
    case AssessmentCategory.multisensory:
      return Colors.pinkAccent;
    case AssessmentCategory.emotional:
      return AppTheme.accentGold;
  }
}

class _AnalyzingOverlay extends StatefulWidget {
  const _AnalyzingOverlay();

  @override
  State<_AnalyzingOverlay> createState() => _AnalyzingOverlayState();
}

class _AnalyzingOverlayState extends State<_AnalyzingOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Container(
              color: Colors.black.withValues(alpha: 0.18),
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.98),
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.12),
                        blurRadius: 28,
                        offset: const Offset(0, 14),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 72,
                        height: 72,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            SizedBox(
                              width: 72,
                              height: 72,
                              child: CircularProgressIndicator(
                                value: null,
                                strokeWidth: 6,
                                color: AppTheme.accentBlue.withValues(alpha: 0.75),
                              ),
                            ),
                            Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: AppTheme.accentBlue.withValues(alpha: 0.08),
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.auto_awesome_rounded,
                                color: AppTheme.accentBlue,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Analyzing with AI',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Scoring the response and preparing the next adaptive item.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.grey.shade700,
                            ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (index) {
                          final phase = ((_controller.value * 3) - index).abs();
                          final intensity = (1 - phase.clamp(0.0, 1.0)).clamp(0.0, 1.0);
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Transform.translate(
                              offset: Offset(0, -6 * intensity),
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: [
                                    AppTheme.accentBlue,
                                    AppTheme.accentGreen,
                                    AppTheme.accentGold,
                                  ][index].withValues(alpha: 0.4 + intensity * 0.55),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
