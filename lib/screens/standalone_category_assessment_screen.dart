import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;

import '../services/assessment_service.dart';
import '../services/question_service.dart';
import '../services/screening_logic.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';
import 'report_screen.dart';

class StandaloneCategoryAssessmentScreen extends StatefulWidget {
  final AssessmentCategory category;
  final Map<String, dynamic> user;
  final int userId;

  const StandaloneCategoryAssessmentScreen({
    super.key,
    required this.category,
    required this.user,
    required this.userId,
  });

  @override
  State<StandaloneCategoryAssessmentScreen> createState() =>
      _StandaloneCategoryAssessmentScreenState();
}

class _StandaloneCategoryAssessmentScreenState
    extends State<StandaloneCategoryAssessmentScreen> {
  final QuestionService _questionService = QuestionService();
  final TextEditingController _textController = TextEditingController();
  final stt.SpeechToText _speech = stt.SpeechToText();
  Timer? _timer;

  AssessmentItem? _item;
  bool _loading = true;
  bool _saving = false;
  bool _timeExpired = false;
  bool _isListening = false;
  int _remainingSeconds = 0;
  String _sequenceInput = '';
  String _speechText = '';
  String _lastError = '';
  final Set<String> _selectedExecutiveItems = <String>{};

  @override
  void initState() {
    super.initState();
    _loadItem();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _speech.stop();
    _textController.dispose();
    super.dispose();
  }

  Future<void> _loadItem() async {
    final age = widget.user['age'] as int? ?? 8;
    final grade = widget.user['grade']?.toString() ?? '3';
    final difficulty = _difficultyFor(age, grade);
    final item = await _questionService.generateDynamicQuestion(
      widget.category,
      difficulty,
      age: age,
      grade: grade,
    );
    if (!mounted) return;
    setState(() {
      _item = item;
      _loading = false;
    });
    _startTimer(item);
  }

  int _difficultyFor(int age, String grade) {
    final parsedGrade = int.tryParse(RegExp(r'\d+').firstMatch(grade)?.group(0) ?? '');
    if (age >= 11 || (parsedGrade ?? 0) >= 5) return 3;
    if (age >= 9 || (parsedGrade ?? 0) >= 3) return 2;
    return 1;
  }

  void _startTimer(AssessmentItem item) {
    _timer?.cancel();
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

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _item == null) {
        timer.cancel();
        return;
      }
      if (_remainingSeconds <= 1) {
        timer.cancel();
        _handleTimeout();
        return;
      }
      setState(() => _remainingSeconds--);
    });
  }

  Future<void> _handleTimeout() async {
    if (!mounted || _item == null || _saving) return;
    _timer?.cancel();
    setState(() {
      _timeExpired = true;
      _remainingSeconds = 0;
    });
    final timedResponse = _item!.category == AssessmentCategory.ran
        ? _speechText
        : _textController.text;
    await _submitAnswer(timedResponse, allowEmpty: true);
  }

  Future<void> _startListening() async {
    if (_isListening) return;
    final available = await _speech.initialize();
    if (!available) {
      if (!mounted) return;
      setState(
        () => _lastError = 'Speech recognition is unavailable on this device.',
      );
      return;
    }

    if (!mounted) return;
    setState(() {
      _isListening = true;
      _lastError = '';
      _speechText = '';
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

  Future<void> _submitAnswer(String value, {bool allowEmpty = false}) async {
    if (_item == null || (!allowEmpty && value.trim().isEmpty) || _saving) {
      return;
    }

    _timer?.cancel();
    setState(() => _saving = true);

    final accuracy = _scoreItem(_item!, value);
    await AssessmentService().saveResult(
      userId: widget.userId,
      moduleType: _item!.category.name,
      accuracy: accuracy,
      fluency: 0,
      errorsJson: jsonEncode({
        'prompt': _item!.prompt,
        'content': _item!.content,
        'expected': _item!.expectedOutput,
        'user_response': value,
        'mode': 'standalone_module',
      }),
    );

    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      buildStandardRoute(
        ReportScreen(userId: widget.userId, user: widget.user),
      ),
    );
  }

  double _scoreItem(AssessmentItem item, String answer) {
    switch (item.category) {
      case AssessmentCategory.readingFluency:
      case AssessmentCategory.pseudoword:
      case AssessmentCategory.morphology:
      case AssessmentCategory.workingMemory:
        return ScreeningLogic.calculateAccuracy(
          item.expectedOutput.toString(),
          answer,
        );
      case AssessmentCategory.ran:
        return ScreeningLogic.calculateRanAccuracy(
          item.expectedOutput.toString(),
          answer,
        );
      default:
        return answer == item.expectedOutput.toString() ? 100 : 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final item = _item!;

    return Scaffold(
      appBar: AppBar(title: Text(_titleFor(item.category))),
      body: SafeArea(
        child: Stack(
          children: [
            ListView(
              padding: const EdgeInsets.all(24),
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Chip(
                            avatar: const Icon(
                              Icons.auto_awesome_rounded,
                              size: 18,
                            ),
                            label: Text(
                              item.missionTitle.isEmpty
                                  ? _titleFor(item.category)
                                  : item.missionTitle,
                            ),
                          ),
                          Chip(
                            label: Text(
                              '${item.challengeMeta['stars'] ?? 1} star score',
                            ),
                          ),
                          Chip(
                            label: Text(
                              item.challengeMeta['difficultyLabel']?.toString() ??
                                  'Task',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        item.prompt,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        item.reward.isNotEmpty
                            ? item.reward
                            : 'Complete the task, then submit once the response is ready.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade700,
                        ),
                      ),
                      if (item.hint.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: AppTheme.accentBlue.withValues(alpha: 0.06),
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
                ),
                const SizedBox(height: 20),
                _buildBodyFor(item),
              ],
            ),
            if (item.timeLimitSeconds > 0)
              Positioned(
                top: 10,
                left: 16,
                right: 16,
                child: _CompactTimerBar(
                  title: item.missionTitle.isEmpty
                      ? _titleFor(item.category)
                      : item.missionTitle,
                  remainingSeconds: _remainingSeconds,
                  timeExpired: _timeExpired,
                ),
              ),
            if (_saving) const _AnalyzingOverlay(),
          ],
        ),
      ),
    );
  }

  Widget _buildBodyFor(AssessmentItem item) {
    switch (item.category) {
      case AssessmentCategory.visualDiscrimination:
        final content = item.content as Map<String, dynamic>;
        final options = List<String>.from(content['options']);
        return _choiceSection(
          header: Center(
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.accentBlue.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(24),
              ),
              child: Text(
                content['target'],
                style: const TextStyle(
                  fontSize: 96,
                  color: AppTheme.accentBlue,
                ),
              ),
            ),
          ),
          options: options,
        );
      case AssessmentCategory.inference:
        final content = item.content as Map<String, dynamic>;
        final options = List<String>.from(content['options']);
        return _choiceSection(
          header: Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                content['passage'].toString(),
                style: const TextStyle(height: 1.5),
              ),
            ),
          ),
          options: options,
        );
      case AssessmentCategory.ran:
        final entries = List<String>.from(item.content as List);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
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
                    'Tap the microphone, say the sequence out loud, and the app will capture it automatically.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade700,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: entries.map(_buildRanTile).toList(),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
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
            if (_lastError.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(_lastError, style: const TextStyle(color: Colors.red)),
            ],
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
                onPressed: (_speechText.trim().isEmpty || _isListening || _saving)
                    ? null
                    : () => _submitAnswer(_speechText.trim()),
                child: Text(_saving ? 'Saving...' : 'Analyse speech'),
              ),
            ),
          ],
        );
      case AssessmentCategory.pseudoword:
        final data = item.content as Map<String, dynamic>;
        final word = data['word'].toString();
        final choices = List<String>.from(data['choices'] as List);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.accentBlue.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(20),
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
                  const SizedBox(height: 10),
                  Text(
                    word,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 32,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 3,
                      color: AppTheme.accentBlue,
                    ),
                  ),
                  if (item.timeLimitSeconds > 0)
                    Chip(
                      label: Text(
                        _timeExpired ? 'Time up' : '${_remainingSeconds}s left',
                      ),
                      backgroundColor: _timeExpired
                          ? Colors.red.withValues(alpha: 0.12)
                          : AppTheme.accentBlue.withValues(alpha: 0.08),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Tap the chunks in order. This replaces speech recognition for nonsense words.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: choices
                  .map(
                    (choice) => ActionChip(
                      label: Text(choice),
                      onPressed: () =>
                          setState(() => _textController.text += choice),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _textController,
              decoration: const InputDecoration(
                labelText: 'Built word',
                hintText: 'Tap the chunks above to build the answer',
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _textController.clear()),
                  child: const Text('Clear'),
                ),
                const Spacer(),
                ElevatedButton(
                  onPressed: _saving
                      ? null
                      : () => _submitAnswer(_textController.text),
                  child: Text(_saving ? 'Saving...' : 'Submit word'),
                ),
              ],
            ),
          ],
        );
      case AssessmentCategory.emotional:
        return _buildEmotionalUi(item);
      case AssessmentCategory.attention:
        final data = item.content as Map<String, dynamic>;
        final target = data['target'].toString();
        final symbols = List<String>.from(data['symbols']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Target: $target',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: symbols
                  .map(
                    (symbol) => OutlinedButton(
                      onPressed: () =>
                          _submitAnswer(symbol == target ? 'Found' : symbol),
                      child: Text(symbol, style: const TextStyle(fontSize: 22)),
                    ),
                  )
                  .toList(),
            ),
          ],
        );
      case AssessmentCategory.executiveFunction:
        final data = item.content as Map<String, dynamic>;
        final items = List<String>.from(data['items']);
        final categories = List<String>.from(data['categories']);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Categories: ${categories.join(' / ')}',
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: items
                  .map(
                    (entry) => FilterChip(
                      label: Text(entry),
                      selected: _selectedExecutiveItems.contains(entry),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _selectedExecutiveItems.add(entry);
                          } else {
                            _selectedExecutiveItems.remove(entry);
                          }
                        });
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: _selectedExecutiveItems.length == items.length
                  ? () => _submitAnswer('Sorted')
                  : null,
              child: const Text('Submit sorting'),
            ),
          ],
        );
      case AssessmentCategory.multisensory:
        final pattern = List<String>.from(item.content as List);
        final choices = pattern.toSet().toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              children: pattern
                  .map(
                    (entry) =>
                        Text(entry, style: const TextStyle(fontSize: 34)),
                  )
                  .toList(),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: choices
                  .map(
                    (entry) => ChoiceChip(
                      label: Text(entry, style: const TextStyle(fontSize: 24)),
                      selected: false,
                      onSelected: (_) =>
                          setState(() => _sequenceInput += entry),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 16),
            Text('Your sequence: $_sequenceInput'),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: () => setState(() => _sequenceInput = ''),
                  child: const Text('Clear'),
                ),
                const SizedBox(width: 12),
                ElevatedButton(
                  onPressed: _sequenceInput.isEmpty
                      ? null
                      : () => _submitAnswer(_sequenceInput),
                  child: const Text('Submit'),
                ),
              ],
            ),
          ],
        );
      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Text(
                item.content.toString(),
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _textController,
              maxLines: item.category == AssessmentCategory.handwriting ? 4 : 2,
              decoration: InputDecoration(
                hintText: item.category == AssessmentCategory.handwriting
                    ? 'Describe or type the written response here'
                    : 'Enter your response',
              ),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _saving
                  ? null
                  : () => _submitAnswer(_textController.text),
              child: Text(_saving ? 'Saving...' : 'Submit response'),
            ),
          ],
        );
    }
  }

  Widget _choiceSection({
    required Widget header,
    required List<String> options,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        header,
        const SizedBox(height: 16),
        ...options.map(
          (option) => Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: _saving ? null : () => _submitAnswer(option),
                child: Text(option),
              ),
            ),
          ),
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
                  onTap: _saving
                      ? null
                      : () => _submitAnswer(sentiments[index]),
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

  String _titleFor(AssessmentCategory category) {
    return category.name.replaceAllMapped(
      RegExp(r'([a-z])([A-Z])'),
      (match) => '${match.group(1)} ${match.group(2)}',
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
      duration: const Duration(milliseconds: 1400),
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
              color: Colors.black.withValues(alpha: 0.16),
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
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 66,
                        height: 66,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CircularProgressIndicator(
                              strokeWidth: 6,
                              color: AppTheme.accentBlue.withValues(alpha: 0.7),
                            ),
                            const Icon(
                              Icons.auto_awesome_rounded,
                              color: AppTheme.accentBlue,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Analyzing',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Scoring the response and preparing the next task.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Colors.grey.shade700,
                            ),
                      ),
                      const SizedBox(height: 14),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: List.generate(3, (index) {
                          final phase = ((_controller.value * 3) - index).abs();
                          final intensity = (1 - phase.clamp(0.0, 1.0)).clamp(0.0, 1.0);
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: [
                                  AppTheme.accentBlue,
                                  AppTheme.accentGreen,
                                  AppTheme.accentGold,
                                ][index].withValues(alpha: 0.35 + intensity * 0.55),
                                shape: BoxShape.circle,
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

class _CompactTimerBar extends StatelessWidget {
  final String title;
  final int remainingSeconds;
  final bool timeExpired;

  const _CompactTimerBar({
    required this.title,
    required this.remainingSeconds,
    required this.timeExpired,
  });

  @override
  Widget build(BuildContext context) {
    final label = timeExpired ? 'Time up' : '$remainingSeconds s left';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppTheme.accentBlue.withValues(alpha: 0.94),
            AppTheme.accentGreen.withValues(alpha: 0.84),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentBlue.withValues(alpha: 0.22),
            blurRadius: 14,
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
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}
