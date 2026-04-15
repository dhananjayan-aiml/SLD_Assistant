import 'dart:math';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import '../services/gemma_service.dart';

enum AssessmentCategory {
  readingFluency,
  handwriting,
  visualDiscrimination,
  ran,
  pseudoword,
  morphology,
  workingMemory,
  multisensory,
  attention,
  executiveFunction,
  inference,
  emotional,
}

class AssessmentItem {
  final String id;
  final AssessmentCategory category;
  final String prompt;
  final dynamic content; // String for text, List for RAN grids, etc.
  final dynamic expectedOutput;
  final int difficulty; // 1 to 5
  final String missionTitle;
  final String reward;
  final String hint;
  final int timeLimitSeconds;
  final Map<String, dynamic> challengeMeta;

  AssessmentItem({
    required this.id,
    required this.category,
    required this.prompt,
    required this.content,
    required this.expectedOutput,
    this.difficulty = 1,
    this.missionTitle = '',
    this.reward = '',
    this.hint = '',
    this.timeLimitSeconds = 0,
    Map<String, dynamic>? challengeMeta,
  }) : challengeMeta = challengeMeta ?? const {};
}

class QuestionService {
  static final QuestionService _instance = QuestionService._internal();
  factory QuestionService() => _instance;
  QuestionService._internal();

  final List<AssessmentItem> _staticPool = [
    // --- Attention & Speed ---
    AssessmentItem(
      id: 'att_1',
      category: AssessmentCategory.attention,
      prompt: 'Find and tap the target symbol as fast as you can!',
      content: {
        'target': '🎯',
        'symbols': [
          '🍎',
          '🍌',
          '🎯',
          '🍇',
          '🍒',
          '🍓',
          '🎯',
          '🥝',
          '🫐',
          '🎯',
          '🍋',
          '🍊',
          '🎯',
          '🥑',
          '🥦',
          '🎯',
          '🥕',
          '🌽',
        ],
      },
      expectedOutput: 'Found',
    ),

    // --- Executive Function ---
    AssessmentItem(
      id: 'exec_1',
      category: AssessmentCategory.executiveFunction,
      prompt: 'Sort the items into their correct categories.',
      content: {
        'items': ['Apple', 'Dog', 'Banana', 'Cat', 'Orange', 'Bird'],
        'categories': ['Fruits', 'Animals'],
        'correctAssignments': {
          'Apple': 'Fruits',
          'Banana': 'Fruits',
          'Orange': 'Fruits',
          'Dog': 'Animals',
          'Cat': 'Animals',
          'Bird': 'Animals',
        },
      },
      expectedOutput: 'Sorted',
    ),

    // --- Multisensory ---
    AssessmentItem(
      id: 'mult_1',
      category: AssessmentCategory.multisensory,
      prompt: 'Watch the pattern and repeat it!',
      content: ['🔴', '🔵', '🟡', '🔴'],
      expectedOutput: '🔴🔵🟡🔴',
    ),

    // --- Emotional Check ---
    AssessmentItem(
      id: 'emo_1',
      category: AssessmentCategory.emotional,
      prompt: 'How are you feeling right now?',
      content: ['Happy', 'Focused', 'Tired', 'Frustrated', 'Confused'],
      expectedOutput: 'Happy',
    ),

    // --- Reading Fluency (3rd-5th Grade Passages) ---
    AssessmentItem(
      id: 'read_1',
      category: AssessmentCategory.readingFluency,
      prompt: 'Read the passage first. When ready, answer the question aloud.',
      content: {
        'passage':
            'The old oak tree stood at the center of the park. Its branches reached high into the blue sky.',
        'question': 'Where did the tree stand?',
      },
      expectedOutput: 'in the park',
    ),
    AssessmentItem(
      id: 'read_2',
      category: AssessmentCategory.readingFluency,
      prompt: 'Read the passage first. When ready, answer the question aloud.',
      content: {
        'passage':
            'Rustie was a small metallic robot. He liked to help people find lost keys in the tall grass.',
        'question': 'What did Rustie like to help people find?',
      },
      expectedOutput: 'lost keys',
    ),

    // --- Handwriting / Written Expression ---
    AssessmentItem(
      id: 'hand_1',
      category: AssessmentCategory.handwriting,
      prompt:
          'Write the sentence clearly in your own handwriting or type it below for web preview.',
      content: 'The cat sat on the mat.',
      expectedOutput: 'The cat sat on the mat.',
    ),

    // --- Pseudoword Decoding (Phonological Awareness) ---
    AssessmentItem(
      id: 'pseudo_1',
      category: AssessmentCategory.pseudoword,
      prompt: 'Read this made-up word:',
      content: 'flirp',
      expectedOutput: 'flirp',
    ),
    AssessmentItem(
      id: 'pseudo_2',
      category: AssessmentCategory.pseudoword,
      prompt: 'Read this made-up word:',
      content: 'storp',
      expectedOutput: 'storp',
    ),
    AssessmentItem(
      id: 'pseudo_3',
      category: AssessmentCategory.pseudoword,
      prompt: 'Read this made-up word:',
      content: 'glank',
      expectedOutput: 'glank',
    ),
    AssessmentItem(
      id: 'pseudo_4',
      category: AssessmentCategory.pseudoword,
      prompt: 'Read this made-up word:',
      content: 'wuzz',
      expectedOutput: 'wuzz',
    ),
    AssessmentItem(
      id: 'pseudo_5',
      category: AssessmentCategory.pseudoword,
      prompt: 'Read this made-up word:',
      content: 'clun',
      expectedOutput: 'clun',
    ),

    // --- Visual Discrimination (Advanced Mirroring) ---
    AssessmentItem(
      id: 'vis_1',
      category: AssessmentCategory.visualDiscrimination,
      prompt: 'Match the target letter:',
      content: {
        'target': 'b',
        'options': ['d', 'p', 'b', 'q'],
      },
      expectedOutput: 'b',
    ),
    AssessmentItem(
      id: 'vis_2',
      category: AssessmentCategory.visualDiscrimination,
      prompt: 'Find the odd one out:',
      content: {
        'target': 'p',
        'options': ['p', 'q', 'p', 'p'],
      },
      expectedOutput: 'q',
    ),

    // --- Morphology & Syntax (Sentence Completion) ---
    AssessmentItem(
      id: 'morph_1',
      category: AssessmentCategory.morphology,
      prompt: 'The boy ____ carefully to school.',
      content: 'walk (past tense)',
      expectedOutput: 'walked',
    ),
    AssessmentItem(
      id: 'morph_2',
      category: AssessmentCategory.morphology,
      prompt: 'There are three ______ on the table.',
      content: 'apple (plural)',
      expectedOutput: 'apples',
    ),
    AssessmentItem(
      id: 'morph_3',
      category: AssessmentCategory.morphology,
      prompt: 'She is the ______ runner in class.',
      content: 'fast (superlative)',
      expectedOutput: 'fastest',
    ),

    // --- RAN (Rapid Automatic Naming) ---
    AssessmentItem(
      id: 'ran_1',
      category: AssessmentCategory.ran,
      prompt: 'Name the colors as fast as you can!',
      content: ['#FF0000', '#00FF00', '#0000FF', '#FFFF00', '#FF00FF'],
      expectedOutput: 'red, green, blue, yellow, magenta',
    ),
    AssessmentItem(
      id: 'ran_2',
      category: AssessmentCategory.ran,
      prompt: 'Name the numbers as fast as you can!',
      content: ['4', '7', '1', '9', '2', '6', '8', '3'],
      expectedOutput: '4, 7, 1, 9, 2, 6, 8, 3',
    ),

    // --- Working Memory (Digit Span) ---
    AssessmentItem(
      id: 'mem_1',
      category: AssessmentCategory.workingMemory,
      prompt: 'Listen and repeat these numbers:',
      content: '5 - 2 - 9',
      expectedOutput: '529',
    ),
    AssessmentItem(
      id: 'mem_2',
      category: AssessmentCategory.workingMemory,
      prompt: 'Listen and repeat these numbers:',
      content: '8 - 1 - 4 - 7',
      expectedOutput: '8147',
    ),

    // --- Inference Reading ---
    AssessmentItem(
      id: 'inf_1',
      category: AssessmentCategory.inference,
      prompt: 'Why did the dog bark at the mailbox?',
      content: {
        'passage':
            'The mail carrier was walking up the driveway with a big yellow box. Max stood by the door and barked loudly.',
        'options': [
          'Because the mail carrier was approaching with a package.',
          'Because Max wanted to go to sleep.',
          'Because the mailbox made a loud sound.',
        ],
      },
      expectedOutput:
          'Because the mail carrier was approaching with a package.',
    ),
  ];

  /// Gets a standard clinical question from the pool based on difficulty
  AssessmentItem getItemsByCategory(
    AssessmentCategory category, {
    int difficulty = 1,
  }) {
    final filtered = _staticPool
        .where(
          (item) => item.category == category && item.difficulty <= difficulty,
        )
        .toList();
    if (filtered.isEmpty) {
      // Fallback to closest difficulty if no exact match
      final anyFromCat = _staticPool
          .where((item) => item.category == category)
          .toList();
      if (anyFromCat.isEmpty) {
        throw Exception("No static items for category $category");
      }
      return anyFromCat[0];
    }
    // Return the hardest one available up to the requested difficulty
    filtered.sort((a, b) => b.difficulty.compareTo(a.difficulty));
    return filtered[0];
  }

  /// Dynamic Question Generation using Gemma
  Future<AssessmentItem> generateDynamicQuestion(
    AssessmentCategory category,
    int currentDifficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) async {
    final gemma = GemmaService();
    final difficulty = currentDifficulty.clamp(1, 5).toInt();
    final taskBlueprint = _taskBlueprintFor(category, difficulty, performanceSummary);

    if (gemma.isLoaded) {
      final variantHints = [
        taskBlueprint,
        _freshnessHint(category, difficulty, performanceSummary),
        _secondFreshnessHint(category, difficulty),
      ];
      for (final hint in variantHints) {
        try {
          final aiResponse = await gemma.generateDynamicQuestion(
            category.name,
            difficulty,
            age: age,
            grade: grade,
            performanceSummary: performanceSummary,
            taskBlueprint: hint,
            recentStimuli: recentStimuli,
          );
          final data = _parseDynamicQuestionResponse(
            aiResponse,
            category,
            difficulty,
            recentStimuli,
          );
          if (data != null) {
            return data;
          }
        } catch (e) {
          if (kDebugMode) {
            print('AI Generation attempt failed, trying a fresh prompt: $e');
          }
        }
      }
    }

    // Fallback to template-based generation if AI is not ready or fails
    return _generateTemplateDynamic(
      category,
      difficulty,
      age: age,
      grade: grade,
      performanceSummary: performanceSummary,
      recentStimuli: recentStimuli,
    );
  }

  AssessmentItem? _parseDynamicQuestionResponse(
    String rawResponse,
    AssessmentCategory category,
    int difficulty,
    List<String> recentStimuli,
  ) {
    try {
      final payload = _extractJsonObject(rawResponse);
      if (payload == null) return null;

      final decoded = jsonDecode(payload);
      if (decoded is! Map) return null;

      final prompt = decoded['prompt']?.toString().trim();
      final missionTitle = decoded['missionTitle']?.toString().trim() ?? '';
      final content = decoded['content'];
      final expectedOutput = decoded['expectedOutput'];
      final reward = decoded['reward']?.toString().trim() ?? '';
      final hint = decoded['hint']?.toString().trim() ?? '';
      final timeLimitSeconds = _parseInt(decoded['timeLimitSeconds']);
      final challengeMeta = decoded['challengeMeta'] is Map
          ? Map<String, dynamic>.from(decoded['challengeMeta'] as Map)
          : <String, dynamic>{};

      if (prompt == null || prompt.isEmpty) return null;
      if (content == null ||
          (content is String && content.trim().isEmpty) ||
          (content is List && content.isEmpty) ||
          (content is Map && content.isEmpty)) {
        return null;
      }

      if (category == AssessmentCategory.pseudoword && content is! Map) {
        return null;
      }

      final normalizedExpected = expectedOutput ?? content.toString();
      final filledMissionTitle = missionTitle.isNotEmpty
          ? missionTitle
          : _defaultMissionTitle(category, difficulty);
      final filledReward = reward.isNotEmpty
          ? reward
          : _defaultReward(category, difficulty);
      final filledHint = hint.isNotEmpty
          ? hint
          : _defaultHint(category, content);
      final filledTimeLimit = timeLimitSeconds > 0
          ? timeLimitSeconds
          : _defaultTimeLimit(category, difficulty);
      final filledChallengeMeta = {
        'difficultyLabel':
            challengeMeta['difficultyLabel']?.toString() ??
            _difficultyLabel(difficulty),
        'stars': challengeMeta['stars'] ?? _starsForDifficulty(difficulty),
        'modality':
            challengeMeta['modality']?.toString() ?? _modalityFor(category),
        ...challengeMeta,
      };

      final repeatedSignature = [
        prompt,
        filledMissionTitle,
        content.toString(),
        normalizedExpected.toString(),
      ].join(' | ');
      if (_looksGenericPrompt(category, prompt, content)) {
        return null;
      }
      if (_looksRepeated(repeatedSignature, recentStimuli)) {
        return null;
      }

      return AssessmentItem(
        id: 'dyn_${category.name}_${DateTime.now().millisecondsSinceEpoch}',
        category: category,
        prompt: prompt,
        content: content,
        expectedOutput: normalizedExpected,
        difficulty: difficulty,
        missionTitle: filledMissionTitle,
        reward: filledReward,
        hint: filledHint,
        timeLimitSeconds: filledTimeLimit,
        challengeMeta: filledChallengeMeta,
      );
    } catch (_) {
      return null;
    }
  }

  String? _extractJsonObject(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;

    final directStart = trimmed.indexOf('{');
    final directEnd = trimmed.lastIndexOf('}');
    if (directStart >= 0 && directEnd > directStart) {
      return trimmed.substring(directStart, directEnd + 1);
    }

    return null;
  }

  AssessmentItem _generateTemplateDynamic(
    AssessmentCategory category,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) {
    final random = Random();
    switch (category) {
      case AssessmentCategory.readingFluency:
        return _generateReadingMission(
          random,
          difficulty,
          age: age,
          grade: grade,
          performanceSummary: performanceSummary,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.visualDiscrimination:
        return _generateVisualMission(
          random,
          difficulty,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.ran:
        return _generateRanMission(
          random,
          difficulty,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.pseudoword:
        return _generatePseudowordMission(
          random,
          difficulty,
          age: age,
          grade: grade,
          performanceSummary: performanceSummary,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.morphology:
        return _generateMorphologyMission(
          random,
          difficulty,
          age: age,
          grade: grade,
          performanceSummary: performanceSummary,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.workingMemory:
        return _generateWorkingMemoryMission(
          random,
          difficulty,
          age: age,
          grade: grade,
          performanceSummary: performanceSummary,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.multisensory:
        return _generateMultisensoryMission(
          random,
          difficulty,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.attention:
        return _generateAttentionMission(
          random,
          difficulty,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.executiveFunction:
        return _generateExecutiveMission(
          random,
          difficulty,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.inference:
        return _generateInferenceMission(
          random,
          difficulty,
          age: age,
          grade: grade,
          performanceSummary: performanceSummary,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.handwriting:
        return _generateHandwritingMission(
          random,
          difficulty,
          age: age,
          grade: grade,
          performanceSummary: performanceSummary,
          recentStimuli: recentStimuli,
        );
      case AssessmentCategory.emotional:
        return _generateEmotionalMission(
          random,
          difficulty,
          recentStimuli: recentStimuli,
        );
    }
  }

  String _taskBlueprintFor(
    AssessmentCategory category,
    int difficulty,
    String? performanceSummary,
  ) {
    final performance = (performanceSummary ?? '').toLowerCase();
    final struggle = performance.contains('below') ||
        performance.contains('low') ||
        performance.contains('hard') ||
        performance.contains('struggle') ||
        performance.contains('error');
    final mastery = performance.contains('high') ||
        performance.contains('strong') ||
        performance.contains('accurate') ||
        performance.contains('easy');

    switch (category) {
      case AssessmentCategory.readingFluency:
        if (difficulty <= 2 || struggle) {
          return 'Use a short passage with one direct comprehension question and one visual detail to keep the load manageable.';
        }
        if (mastery) {
          return 'Use a passage with inference, sequencing, or cause-effect reasoning so the learner must think beyond literal recall.';
        }
        return 'Use a fresh short passage with one new comprehension angle, avoiding the same opening sentence or question type.';
      case AssessmentCategory.visualDiscrimination:
        return difficulty >= 4
            ? 'Use near-miss distractors, mirrored letters, or subtly rotated symbols.'
            : 'Use a clear target and a small set of visually similar distractors.';
      case AssessmentCategory.ran:
        return difficulty >= 4
            ? 'Use a longer symbol/color/number run with a mixed naming rule to test speed and consistency.'
            : 'Use a compact naming run with a fresh sequence that has not appeared recently.';
      case AssessmentCategory.pseudoword:
        return difficulty >= 4
            ? 'Use a two-syllable chunk-building puzzle with one distractor chunk that looks plausible but is wrong.'
            : 'Use a short chunk-building decoding task with one pronounceable nonsense word and a few distractors.';
      case AssessmentCategory.morphology:
        return difficulty >= 4
            ? 'Use a sentence-completion task that tests tense, agreement, or derivation with minimal cueing.'
            : 'Use a simple sentence-completion task with one clear grammar clue.';
      case AssessmentCategory.workingMemory:
        return difficulty >= 4
            ? 'Use a longer sequence or rule-switching memory task with a mild distractor element.'
            : 'Use a short repeat-back sequence that is new and not visually similar to recent trials.';
      case AssessmentCategory.multisensory:
        return difficulty >= 4
            ? 'Use a pattern with a rule change or a two-step repeat task that requires tracking.'
            : 'Use a simple repeating pattern with a fresh visual rhythm.';
      case AssessmentCategory.attention:
        return difficulty >= 4
            ? 'Use a target hunt with repeated distractors and one subtle target variant to test sustained attention.'
            : 'Use a clean target-hunt task with a fresh distractor set.';
      case AssessmentCategory.executiveFunction:
        return difficulty >= 4
            ? 'Use a sorting task with multi-rule categories or a switch rule to test flexibility.'
            : 'Use a simple sorting task with a small set of items and clear category labels.';
      case AssessmentCategory.inference:
        return difficulty >= 4
            ? 'Use a brief story with an implied clue and three plausible answer choices.'
            : 'Use a short story with one inference question and fresh wording.';
      case AssessmentCategory.handwriting:
        return difficulty >= 4
            ? 'Use a visually richer sentence that probes spacing, baseline control, and letter formation.'
            : 'Use a short sentence that is easy to copy but still clinically informative.';
      case AssessmentCategory.emotional:
        return difficulty >= 4
            ? 'Use a classroom or task-state scenario that screens frustration tolerance, self-monitoring, or engagement.'
            : 'Use a simple scenario-based choice that helps screen task engagement rather than a vague feeling check.';
    }
  }

  String _freshnessHint(
    AssessmentCategory category,
    int difficulty,
    String? performanceSummary,
  ) {
    final summary = (performanceSummary ?? '').trim();
    return [
      'Task family should be distinct from prior ${category.name} items.',
      if (summary.isNotEmpty) 'Recent performance cue: $summary',
      'Use new wording, a new answer shape, and a different surface format.',
    ].join(' ');
  }

  String _secondFreshnessHint(AssessmentCategory category, int difficulty) {
    return switch (category) {
      AssessmentCategory.readingFluency =>
        'Try a different reading style: literal detail, sequencing, why/how, or brief inference.',
      AssessmentCategory.visualDiscrimination =>
        'Shift between letters, symbols, colors, and mirrored forms so the screen does not feel repetitive.',
      AssessmentCategory.ran =>
        'Avoid the same sequence shape or same starting item as earlier trials.',
      AssessmentCategory.pseudoword =>
        'Use a different chunk pattern and a different nonsense-word length than the last attempt.',
      AssessmentCategory.morphology =>
        'Vary tense, plurality, agreement, or prefix/suffix focus.',
      AssessmentCategory.workingMemory =>
        'Vary the sequence length, modality, and order rule.',
      AssessmentCategory.multisensory =>
        'Vary the pattern rhythm or introduce a single rule change.',
      AssessmentCategory.attention =>
        'Use a new target symbol and a new distractor mix.',
      AssessmentCategory.executiveFunction =>
        'Vary the category labels and the item set so sorting is not identical.',
      AssessmentCategory.inference =>
        'Use a new story setting and a different implied clue.',
      AssessmentCategory.handwriting =>
        'Change the sentence structure and vocabulary so the copy task is not stale.',
      AssessmentCategory.emotional =>
        'Use a different classroom context and a different state check so the prompt stays fresh.',
    };
  }

  bool _looksRepeated(String candidate, List<String> recentStimuli) {
    final normalizedCandidate = _normalizeStimulus(candidate);
    if (normalizedCandidate.isEmpty) return false;
    for (final stimulus in recentStimuli) {
      final normalizedRecent = _normalizeStimulus(stimulus);
      if (normalizedRecent.isEmpty) continue;
      if (normalizedCandidate == normalizedRecent ||
          normalizedCandidate.contains(normalizedRecent) ||
          normalizedRecent.contains(normalizedCandidate)) {
        return true;
      }
    }
    return false;
  }

  bool _looksGenericPrompt(
    AssessmentCategory category,
    String prompt,
    dynamic content,
  ) {
    final text = '$prompt ${content.toString()}'.toLowerCase();
    const stalePhrases = [
      'read the passage first',
      'answer the question aloud',
      'how are you feeling right now',
      'choose the feeling that best matches',
      'capture and review the handwriting sample',
      'find and tap the target symbol as fast as you can',
      'sort the items into their correct categories',
      'repeat the pattern exactly',
      'read this made-up word',
    ];
    if (stalePhrases.any(text.contains)) {
      return true;
    }

    if (category == AssessmentCategory.emotional &&
        text.contains('how are you feeling')) {
      return true;
    }

    return false;
  }

  String _normalizeStimulus(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  int _parseInt(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? 0;
  }

  int _gradeToInt(String grade) {
    final digits = RegExp(r'\d+').firstMatch(grade)?.group(0);
    return int.tryParse(digits ?? '') ?? 0;
  }

  String _difficultyLabel(int difficulty) {
    if (difficulty <= 2) return 'Warm-up';
    if (difficulty == 3) return 'Task';
    if (difficulty == 4) return 'Timed Task';
    return 'Advanced Task';
  }

  int _starsForDifficulty(int difficulty) {
    if (difficulty <= 1) return 1;
    if (difficulty <= 3) return 2;
    return 3;
  }

  String _modalityFor(AssessmentCategory category) {
    switch (category) {
      case AssessmentCategory.readingFluency:
      case AssessmentCategory.pseudoword:
      case AssessmentCategory.morphology:
      case AssessmentCategory.inference:
        return 'text';
      case AssessmentCategory.visualDiscrimination:
      case AssessmentCategory.handwriting:
      case AssessmentCategory.multisensory:
        return 'mixed';
      case AssessmentCategory.ran:
      case AssessmentCategory.workingMemory:
      case AssessmentCategory.attention:
        return 'mixed';
      case AssessmentCategory.executiveFunction:
      case AssessmentCategory.emotional:
        return 'text';
    }
  }

  String _defaultMissionTitle(AssessmentCategory category, int difficulty) {
    switch (category) {
      case AssessmentCategory.readingFluency:
        return 'Reading Task ${difficulty.toString()}';
      case AssessmentCategory.visualDiscrimination:
        return 'Mirror Match';
      case AssessmentCategory.ran:
        return 'Timed Naming';
      case AssessmentCategory.pseudoword:
        return 'Decoding Task';
      case AssessmentCategory.morphology:
        return 'Grammar Task';
      case AssessmentCategory.workingMemory:
        return 'Memory Sequence';
      case AssessmentCategory.multisensory:
        return 'Pattern Task';
      case AssessmentCategory.attention:
        return 'Attention Task';
      case AssessmentCategory.executiveFunction:
        return 'Sorting Task';
      case AssessmentCategory.inference:
        return 'Inference Task';
      case AssessmentCategory.handwriting:
        return 'Write Sample';
      case AssessmentCategory.emotional:
        return 'Check-in';
    }
  }

  String _defaultReward(AssessmentCategory category, int difficulty) {
    return 'Earn ${_starsForDifficulty(difficulty)} star${_starsForDifficulty(difficulty) == 1 ? '' : 's'} for $category';
  }

  String _defaultHint(AssessmentCategory category, dynamic content) {
    switch (category) {
      case AssessmentCategory.visualDiscrimination:
        return 'Look carefully at mirrored shapes and near-match options.';
      case AssessmentCategory.ran:
        return 'Say the sequence in order as quickly and accurately as possible.';
      case AssessmentCategory.pseudoword:
        return 'Sound it out slowly, then blend the syllables.';
      case AssessmentCategory.morphology:
        return 'Check the sentence tense and agreement clues.';
      case AssessmentCategory.workingMemory:
        return 'Hold the full sequence before entering it.';
      case AssessmentCategory.inference:
        return 'Look for the clue that is implied rather than directly stated.';
      case AssessmentCategory.handwriting:
        return 'Focus on spacing, size, and clarity.';
      case AssessmentCategory.attention:
        return 'Tap only the target symbol and ignore distractors.';
      case AssessmentCategory.executiveFunction:
        return 'Place each item in the category that best fits.';
      case AssessmentCategory.multisensory:
        return 'Repeat the pattern exactly, then watch for the rule change.';
      case AssessmentCategory.readingFluency:
        return 'Read smoothly and keep the meaning in mind.';
      case AssessmentCategory.emotional:
        return 'Pick the response that best matches the current feeling.';
    }
  }

  int _defaultTimeLimit(AssessmentCategory category, int difficulty) {
    switch (category) {
      case AssessmentCategory.ran:
      case AssessmentCategory.attention:
        return 20 + (difficulty * 5);
      case AssessmentCategory.workingMemory:
        return 25 + (difficulty * 4);
      case AssessmentCategory.readingFluency:
      case AssessmentCategory.inference:
        return 35 + (difficulty * 6);
      default:
        return 25 + (difficulty * 3);
    }
  }

  AssessmentItem _buildItem({
    required AssessmentCategory category,
    required int difficulty,
    required String prompt,
    required dynamic content,
    required dynamic expectedOutput,
    String? missionTitle,
    String? reward,
    String? hint,
    int? timeLimitSeconds,
    Map<String, dynamic>? challengeMeta,
  }) {
    final meta = <String, dynamic>{
      'difficultyLabel': _difficultyLabel(difficulty),
      'stars': _starsForDifficulty(difficulty),
      'modality': _modalityFor(category),
      if (challengeMeta != null) ...challengeMeta,
    };

    return AssessmentItem(
      id: 'dyn_${category.name}_${DateTime.now().millisecondsSinceEpoch}',
      category: category,
      prompt: prompt,
      content: content,
      expectedOutput: expectedOutput,
      difficulty: difficulty,
      missionTitle: missionTitle ?? _defaultMissionTitle(category, difficulty),
      reward: reward ?? _defaultReward(category, difficulty),
      hint: hint ?? _defaultHint(category, content),
      timeLimitSeconds:
          timeLimitSeconds ?? _defaultTimeLimit(category, difficulty),
      challengeMeta: meta,
    );
  }

  T _pickFreshEntry<T>(
    List<T> entries,
    List<String> recentStimuli,
    String Function(T entry) signature,
  ) {
    if (entries.isEmpty) {
      throw StateError('No entries available for dynamic generation.');
    }

    final recent = recentStimuli
        .map((text) => text.toLowerCase())
        .toSet();
    final fresh = entries
        .where((entry) => !recent.contains(signature(entry).toLowerCase()))
        .toList();

    if (fresh.isNotEmpty) {
      return fresh[Random().nextInt(fresh.length)];
    }

    return entries[Random().nextInt(entries.length)];
  }

  String _pickFreshSentence(List<String> sentences, List<String> recentStimuli) {
    final recent = recentStimuli.map((text) => text.toLowerCase()).toSet();
    final fresh = sentences
        .where((sentence) => !recent.contains(sentence.toLowerCase()))
        .toList();
    if (fresh.isNotEmpty) {
      return fresh[Random().nextInt(fresh.length)];
    }
    return sentences[Random().nextInt(sentences.length)];
  }

  AssessmentItem _generateReadingMission(
    Random random,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) {
    final olderLearner = age >= 10 || _gradeToInt(grade) >= 5;
    final summary = performanceSummary?.toLowerCase() ?? '';
    final struggleCue = summary.contains('low');
    final strongCue = summary.contains('high') || summary.contains('increase complexity');
    final passages = [
      (
        prompt: 'Read the passage first, then answer the question aloud.',
        passage:
            'The old oak tree stood at the center of the park. Its branches reached high into the blue sky.',
        question: 'Where did the tree stand?',
        answer: 'in the park',
      ),
      (
        prompt: 'Read the passage first, then answer the question aloud.',
        passage:
            'Rustie was a small metallic robot. He helped people find lost keys in the tall grass and always smiled when he finished a task.',
        question: 'What did Rustie help people find?',
        answer: 'lost keys',
      ),
      (
        prompt: olderLearner
            ? 'Read the passage first, then explain the clue aloud.'
            : 'Read the passage first, then answer the question aloud.',
        passage: olderLearner
            ? 'Maya checked the weather before she left home. She packed an umbrella even though the sky looked bright, because the clouds were growing darker by the minute. Later she told her friend that careful planning kept the trip calm and dry.'
            : 'Maya checked the weather before she left home. She packed an umbrella even though the sky looked bright, because the clouds were growing darker by the minute.',
        question: olderLearner
            ? 'Why did Maya pack an umbrella?'
            : 'What did Maya pack before leaving home?',
        answer: olderLearner
            ? 'because the clouds were growing darker'
            : 'an umbrella',
      ),
      (
        prompt: 'Read the passage first, then answer the question aloud.',
        passage: olderLearner
            ? 'During the school fair, Nora walked past the game stalls and noticed the prize table was still full. By the end of the afternoon, the empty basket by the painting booth told her that the blue ribbon had already been claimed.'
            : 'During the school fair, Nora walked past the game stalls and noticed the prize table was still full. By the end of the afternoon, the empty basket told her that the blue ribbon had already been claimed.',
        question: olderLearner
            ? 'What had already happened by the end of the afternoon?'
            : 'What had already been claimed?',
        answer: 'the blue ribbon',
      ),
      (
        prompt: 'Read the passage first, then answer the question aloud.',
        passage:
            'Aarav filled his bottle before the trip because the bus ride would be long. He wanted to stay comfortable and avoid getting thirsty.',
        question: 'Why did Aarav fill his bottle?',
        answer: 'to avoid getting thirsty',
      ),
      (
        prompt: 'Read the passage first, then answer the question aloud.',
        passage:
            'Lina placed the books on the lower shelf first, then moved the heavy atlas to the middle shelf. She wanted the shelf to stay balanced.',
        question: 'What was Lina trying to keep balanced?',
        answer: 'the shelf',
      ),
      (
        prompt: strongCue
            ? 'Read the passage first, then explain the clue aloud.'
            : 'Read the passage first, then answer the question aloud.',
        passage: olderLearner
            ? 'The class prepared for the assembly all morning. By the time the music started, every student had lined up quietly at the door and the teacher was smiling because nothing had been forgotten.'
            : 'The class prepared for the assembly all morning. By the time the music started, every student had lined up quietly at the door.',
        question: olderLearner
            ? 'What does the teacher’s smile suggest?'
            : 'What were the students doing before the music started?',
        answer: olderLearner
            ? 'nothing had been forgotten'
            : 'lined up quietly at the door',
      ),
      (
        prompt: 'Read the passage first, then answer the question aloud.',
        passage:
            'The lemonade stand was empty until the rain stopped. After that, the line grew quickly because everyone wanted a cold drink.',
        question: 'What happened after the rain stopped?',
        answer: 'the line grew quickly',
      ),
    ];
    final selection = _pickFreshEntry(passages, recentStimuli, (entry) => entry.passage);
    final reward = difficulty >= 4
        ? 'Reading accuracy recorded.'
        : 'Reading accuracy recorded.';
    return _buildItem(
      category: AssessmentCategory.readingFluency,
      difficulty: difficulty,
      prompt: selection.prompt,
      content: {
        'passage': selection.passage,
        'question': selection.question,
      },
      expectedOutput: selection.answer,
      missionTitle: difficulty >= 4 ? 'Reading Review' : 'Reading Task',
      reward: reward,
      hint: struggleCue == true
          ? 'Read the passage, then answer the question clearly.'
          : 'Read the passage carefully and answer from memory.',
    );
  }

  AssessmentItem _generateVisualMission(
    Random random,
    int difficulty, {
    List<String> recentStimuli = const [],
  }) {
    final bundles = [
      ('b', ['d', 'p', 'q']),
      ('d', ['b', 'p', 'q']),
      ('p', ['b', 'd', 'q']),
      ('q', ['b', 'd', 'p']),
      ('m', ['w', 'n', 'u']),
      ('w', ['m', 'n', 'u']),
      ('n', ['m', 'w', 'u']),
      ('u', ['m', 'w', 'n']),
      ('h', ['n', 'k', 'b']),
      ('k', ['h', 'p', 'q']),
    ];
    final selected = _pickFreshEntry(bundles, recentStimuli, (entry) => entry.$1);
    final target = selected.$1;
    final distractors = List<String>.from(selected.$2)..shuffle(random);
    final options = [target, ...distractors.take(3)]..shuffle(random);
    return _buildItem(
      category: AssessmentCategory.visualDiscrimination,
      difficulty: difficulty,
      prompt: difficulty >= 4
          ? 'Find the matching target letter in the mirror lane.'
          : 'Choose the letter that matches the target.',
      content: {'target': target, 'options': options},
      expectedOutput: target,
      missionTitle: difficulty >= 4 ? 'Mirror Match' : 'Visual Scan',
      reward: 'Visual accuracy recorded.',
      hint: 'Pay attention to orientation and shape.',
    );
  }

  AssessmentItem _generateRanMission(
    Random random,
    int difficulty, {
    List<String> recentStimuli = const [],
  }) {
    final pools = [
      ['red', 'blue', 'green', 'yellow', 'purple', 'orange'],
      ['1', '4', '7', '2', '9', '3', '6', '8'],
      ['cat', 'sun', 'car', 'hat', 'bus', 'cup'],
      ['moon', 'tree', 'book', 'door', 'fish', 'star'],
    ];
    final pool = _pickFreshEntry(pools, recentStimuli, (entry) => entry.join('-'));
    final length = 4 + difficulty;
    final sequence = List.generate(
      length,
      (_) => pool[random.nextInt(pool.length)],
    );
    return _buildItem(
      category: AssessmentCategory.ran,
      difficulty: difficulty,
      prompt: difficulty >= 4
          ? 'Tap the microphone and recite the sequence aloud as quickly and clearly as you can.'
          : 'Tap the microphone and recite the sequence aloud.',
      content: sequence,
      expectedOutput: sequence.join(', '),
      missionTitle: 'Timed Naming',
      reward: 'Accuracy and speed recorded.',
      hint: 'Move in order and respond clearly.',
      timeLimitSeconds: _defaultTimeLimit(AssessmentCategory.ran, difficulty),
    );
  }

  AssessmentItem _generatePseudowordMission(
    Random random,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) {
    final olderLearner = age >= 10 || _gradeToInt(grade) >= 5;
    final summary = performanceSummary?.toLowerCase() ?? '';
    final strongerChallenge =
        summary.contains('high') || summary.contains('increase complexity');
    final easy = [
      (
        word: olderLearner ? 'clorv' : 'plork',
        chunks: olderLearner ? ['cl', 'or', 'v'] : ['pl', 'or', 'k'],
        distractors: ['bl', 'ar', 'n'],
      ),
      (
        word: olderLearner ? 'snid' : 'tump',
        chunks: olderLearner ? ['sn', 'i', 'd'] : ['t', 'ump'],
        distractors: ['sp', 'a', 't'],
      ),
      (
        word: olderLearner ? 'tump' : 'snid',
        chunks: olderLearner ? ['t', 'ump'] : ['sn', 'i', 'd'],
        distractors: ['sh', 'ing', 'la'],
      ),
    ];
    final medium = [
      (
        word: 'brindle',
        chunks: ['br', 'in', 'd', 'le'],
        distractors: ['pl', 'ou', 'sh'],
      ),
      (
        word: 'floster',
        chunks: ['fl', 'os', 'ter'],
        distractors: ['cr', 'an', 'p'],
      ),
      (
        word: 'drimble',
        chunks: ['dr', 'im', 'ble'],
        distractors: ['sn', 'oo', 'k'],
      ),
    ];
    final hard = [
      (
        word: 'stronth',
        chunks: ['str', 'on', 'th'],
        distractors: ['pl', 'air', 'm'],
      ),
      (
        word: 'clavern',
        chunks: ['cl', 'av', 'ern'],
        distractors: ['sh', 'oy', 't'],
      ),
      (
        word: 'sploane',
        chunks: ['spl', 'oa', 'ne'],
        distractors: ['br', 'ilt', 'z'],
      ),
    ];
    final pool = difficulty <= 2
        ? easy
        : difficulty == 3
        ? medium
        : hard;
    final selected = _pickFreshEntry(pool, recentStimuli, (entry) => entry.word);
    final choices = <String>[...selected.chunks, ...selected.distractors]
      ..shuffle(random);
    return _buildItem(
      category: AssessmentCategory.pseudoword,
      difficulty: difficulty,
      prompt: difficulty >= 4
          ? 'Build the target word by tapping the chunks in order.'
          : 'Build the target word by tapping the chunks in order.',
      content: {
        'word': selected.word,
        'chunks': selected.chunks,
        'choices': choices,
      },
      expectedOutput: selected.word,
      missionTitle: strongerChallenge ? 'Decoding Challenge' : 'Word Builder',
      reward: 'Decoding accuracy recorded.',
      hint: 'Tap the sound chunks in the right order.',
    );
  }

  AssessmentItem _generateMorphologyMission(
    Random random,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) {
    final olderLearner = age >= 10 || _gradeToInt(grade) >= 5;
    final easy = [
      (
        prompt: 'The bird ____ away.',
        clue: 'fly -> past tense',
        answer: 'flew',
      ),
      (
        prompt: 'There are two ____ on the table.',
        clue: 'apple -> plural',
        answer: 'apples',
      ),
    ];
    final medium = [
      (
        prompt: olderLearner
            ? 'The student ____ the report carefully before class.'
            : 'The boy ____ carefully to school.',
        clue: olderLearner ? 'review -> past tense' : 'walk -> past tense',
        answer: olderLearner ? 'reviewed' : 'walked',
      ),
      (
        prompt: 'She is the ____ runner in class.',
        clue: 'fast -> superlative',
        answer: 'fastest',
      ),
    ];
    final hard = [
      (
        prompt: 'Yesterday, the scientist ____ a new planet.',
        clue: 'discover -> past tense',
        answer: 'discovered',
      ),
      (
        prompt: 'The children ____ loudly at the joke.',
        clue: 'laugh -> past tense',
        answer: 'laughed',
      ),
    ];
    final pool = difficulty <= 2
        ? easy
        : difficulty == 3
        ? medium
        : hard;
    final selected = _pickFreshEntry(pool, recentStimuli, (entry) => entry.prompt);
    return _buildItem(
      category: AssessmentCategory.morphology,
      difficulty: difficulty,
      prompt: 'Complete the sentence with the correct form.',
      content: '${selected.prompt}\n\nClue: ${selected.clue}',
      expectedOutput: selected.answer,
      missionTitle: 'Grammar Task',
      reward: 'Grammar accuracy recorded.',
      hint: 'Check tense, number, and agreement.',
    );
  }

  AssessmentItem _generateWorkingMemoryMission(
    Random random,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) {
    final olderLearner = age >= 10 || _gradeToInt(grade) >= 5;
    final summary = performanceSummary?.toLowerCase() ?? '';
    final strongerChallenge =
        summary.contains('high') || summary.contains('increase complexity');
    final supportCue = summary.contains('low');
    final length = supportCue
        ? 2 + difficulty
        : strongerChallenge
        ? 4 + difficulty
        : 3 + difficulty;
    final useDigits = difficulty <= 3 || random.nextBool();
    final sequence = List.generate(
      length,
      (_) => useDigits
          ? (random.nextInt(9) + 1).toString()
          : (olderLearner
                ? ['A', 'B', 'C', 'D', 'E', 'F', 'G', 'H'][random.nextInt(8)]
                : ['A', 'B', 'C', 'D', 'E', 'F', 'G'][random.nextInt(7)]),
    );
    return _buildItem(
      category: AssessmentCategory.workingMemory,
      difficulty: difficulty,
      prompt: supportCue
          ? 'Repeat the short sequence after looking carefully.'
          : strongerChallenge
          ? 'Memory vault: hold the full sequence before answering.'
          : difficulty >= 4
          ? 'Memory vault: hold the full sequence before answering.'
          : 'Repeat the sequence after looking carefully.',
      content: sequence.join(' - '),
      expectedOutput: sequence.join(''),
      missionTitle: 'Memory Sequence',
      reward: 'Sequence accuracy recorded.',
      hint: 'Hold the full chain before you answer.',
    );
  }

  AssessmentItem _generateMultisensoryMission(
    Random random,
    int difficulty, {
    List<String> recentStimuli = const [],
  }) {
    final patterns = [
      ['🔴', '🔵', '🟡', '🔴'],
      ['⭐', '⭐', '⚪', '⭐'],
      ['🟩', '🟨', '🟩', '🟦', '🟩'],
      ['🟠', '🔺', '🟠', '🔺'],
      ['⬛', '⬜', '⬛', '⬜', '⬛'],
    ];
    final pattern = List<String>.from(
      _pickFreshEntry(patterns, recentStimuli, (entry) => entry.join()),
    );
    final extended = difficulty >= 4
        ? [...pattern, pattern.last, pattern.first]
        : pattern;
    return _buildItem(
      category: AssessmentCategory.multisensory,
      difficulty: difficulty,
      prompt: 'Repeat the pattern exactly, then watch for the rule.',
      content: extended,
      expectedOutput: extended.join(),
      missionTitle: difficulty >= 4 ? 'Pattern Task' : 'Pattern Repeat',
      reward: 'Pattern accuracy recorded.',
      hint: 'Keep the order exactly the same.',
      timeLimitSeconds: 30 + (difficulty * 4),
    );
  }

  AssessmentItem _generateAttentionMission(
    Random random,
    int difficulty, {
    List<String> recentStimuli = const [],
  }) {
    final variants = [
      (
        target: '🎯',
        distractors: ['🍎', '🍌', '🍇', '🍋', '🟦', '🟩', '🔺', '🟠'],
      ),
      (
        target: '⭐',
        distractors: ['🍏', '🍐', '🍓', '🍉', '🟪', '🟫', '🔷', '🔶'],
      ),
      (
        target: '🔔',
        distractors: ['🪙', '📘', '📎', '🧩', '🟩', '🟥', '⬛', '⬜'],
      ),
    ];
    final variant = _pickFreshEntry(variants, recentStimuli, (entry) => entry.target);
    final target = variant.target;
    final distractors = List<String>.from(variant.distractors)..shuffle(random);
    final totalSlots = 12 + (difficulty * 2);
    final targetCount = 2 + difficulty;
    final symbols = <String>[];
    for (var i = 0; i < totalSlots; i++) {
      symbols.add(distractors[random.nextInt(distractors.length)]);
    }
    final targetSlots = <int>{};
    while (targetSlots.length < targetCount) {
      targetSlots.add(random.nextInt(totalSlots));
    }
    for (final index in targetSlots) {
      symbols[index] = target;
    }
    return _buildItem(
      category: AssessmentCategory.attention,
      difficulty: difficulty,
      prompt: difficulty >= 4
          ? 'Target hunt: tap every matching symbol before time runs out.'
          : 'Tap every target symbol before time runs out.',
      content: {'target': target, 'symbols': symbols},
      expectedOutput: 'Found',
      missionTitle: difficulty >= 4 ? 'Focus Hunt' : 'Attention Task',
      reward: 'Focus accuracy recorded.',
      hint: 'Only the target counts.',
      timeLimitSeconds: 20 + (difficulty * 5),
    );
  }

  AssessmentItem _generateExecutiveMission(
    Random random,
    int difficulty, {
    List<String> recentStimuli = const [],
  }) {
    final variants = [
      (
        categories: ['Fruits', 'Animals', 'School Tools', 'Vehicles'],
        items: <String, String>{
          'Apple': 'Fruits',
          'Banana': 'Fruits',
          'Dog': 'Animals',
          'Cat': 'Animals',
          'Pencil': 'School Tools',
          'Ruler': 'School Tools',
          'Car': 'Vehicles',
          'Bus': 'Vehicles',
        },
      ),
      (
        categories: ['Foods', 'Clothes', 'Places', 'Actions'],
        items: <String, String>{
          'Rice': 'Foods',
          'Bread': 'Foods',
          'Shirt': 'Clothes',
          'Socks': 'Clothes',
          'School': 'Places',
          'Park': 'Places',
          'Run': 'Actions',
          'Skip': 'Actions',
        },
      ),
      (
        categories: ['Body Parts', 'Nature', 'Transport', 'Tools'],
        items: <String, String>{
          'Hand': 'Body Parts',
          'Eye': 'Body Parts',
          'Tree': 'Nature',
          'Rain': 'Nature',
          'Bike': 'Transport',
          'Train': 'Transport',
          'Hammer': 'Tools',
          'Brush': 'Tools',
        },
      ),
    ];
    final variant = _pickFreshEntry(variants, recentStimuli, (entry) => entry.categories.join('-'));
    final categories = variant.categories;
    final items = variant.items;
    final selectedItems = items.keys.toList()..shuffle(random);
    final selected = selectedItems.take(4 + difficulty).toList();
    final correctAssignments = <String, String>{};
    for (final entry in selected) {
      correctAssignments[entry] = items[entry]!;
    }
    return _buildItem(
      category: AssessmentCategory.executiveFunction,
      difficulty: difficulty,
      prompt: 'Sort each item into the right category.',
      content: {
        'items': selected,
        'categories': categories,
        'correctAssignments': correctAssignments,
      },
      expectedOutput: 'Sorted',
      missionTitle: 'Sorting Task',
      reward: 'Sorting accuracy recorded.',
      hint: 'Use the category that best fits each item.',
    );
  }

  AssessmentItem _generateInferenceMission(
    Random random,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) {
    final olderLearner = age >= 10 || _gradeToInt(grade) >= 5;
    final stories = [
      (
        passage: olderLearner
            ? 'The sky was gray and the wind kept shaking the trees. Nina grabbed her coat before leaving for school, then checked the bus schedule before stepping outside.'
            : 'The sky was gray and the wind kept shaking the trees. Nina grabbed her coat before leaving for school.',
        answer: 'Nina expected cold weather.',
      ),
      (
        passage:
            'The soccer game ended early. Kai smiled because the coach said the team could celebrate with extra water breaks and a snack.',
        answer: 'Kai was happy about a break and snack.',
      ),
      (
        passage:
            'Maya tiptoed past the classroom door while holding a cake box behind her back. Everyone was waiting quietly inside.',
        answer: 'Maya was bringing a surprise.',
      ),
    ];
    final selected = _pickFreshEntry(stories, recentStimuli, (entry) => entry.passage);
    final options = [
      selected.answer,
      'The characters were upset about the weather.',
      'The story is about a random list of objects.',
      'The speaker lost track of the topic.',
    ]..shuffle(random);
    return _buildItem(
      category: AssessmentCategory.inference,
      difficulty: difficulty,
      prompt: 'Read the story and choose the best clue.',
      content: {'passage': selected.passage, 'options': options},
      expectedOutput: selected.answer,
      missionTitle: 'Inference Task',
      reward: 'Inference accuracy recorded.',
      hint: 'Look for what the story implies, not just says.',
    );
  }

  AssessmentItem _generateHandwritingMission(
    Random random,
    int difficulty, {
    int age = 8,
    String grade = '3',
    String? performanceSummary,
    List<String> recentStimuli = const [],
  }) {
    final olderLearner = age >= 10 || _gradeToInt(grade) >= 5;
    final prompts = [
      'The quick brown fox jumps over the lazy dog.',
      olderLearner
          ? 'Write the sentence with clear spacing, smooth slant, and neat letters.'
          : 'Write the sentence with clear spacing and neat letters.',
      olderLearner
          ? 'The bright red balloon floated above the tall trees near the school.'
          : 'The bright red balloon floated above the tall trees.',
    ];
    final sentence = _pickFreshSentence(prompts, recentStimuli);
    return _buildItem(
      category: AssessmentCategory.handwriting,
      difficulty: difficulty,
      prompt: 'Capture and review the handwriting sample.',
      content: sentence,
      expectedOutput: sentence,
      missionTitle: difficulty >= 4 ? 'Handwriting Task' : 'Write Sample',
      reward: 'Handwriting sample recorded.',
      hint: 'Look for spacing, line use, and legibility.',
      timeLimitSeconds: 45 + (difficulty * 5),
    );
  }

  AssessmentItem _generateEmotionalMission(
    Random random,
    int difficulty, {
    List<String> recentStimuli = const [],
  }) {
    final scenarios = [
      (
        prompt:
            'The learner finishes a reading task and keeps looking away from the page. Which state fits best?',
        options: ['Focused', 'Distracted', 'Excited', 'Confused'],
        answer: 'Distracted',
      ),
      (
        prompt:
            'The learner keeps checking the worksheet after every line and asks for the rule again. Which state fits best?',
        options: ['Calm', 'Unsure', 'Ready', 'Proud'],
        answer: 'Unsure',
      ),
      (
        prompt:
            'The learner finishes a matching task quickly and wants to try a harder one. Which state fits best?',
        options: ['Avoiding', 'Confident', 'Tired', 'Frustrated'],
        answer: 'Confident',
      ),
      (
        prompt:
            'The learner rubs their forehead, pauses often, and says the task feels heavy. Which state fits best?',
        options: ['Calm', 'Overloaded', 'Curious', 'Cheerful'],
        answer: 'Overloaded',
      ),
    ];
    final selected = _pickFreshEntry(
      scenarios,
      recentStimuli,
      (entry) => entry.prompt,
    );
    return _buildItem(
      category: AssessmentCategory.emotional,
      difficulty: difficulty,
      prompt: selected.prompt,
      content: selected.options,
      expectedOutput: selected.answer,
      missionTitle: 'Engagement Check',
      reward: 'Observation recorded.',
      hint: 'Choose the state that best matches the situation.',
      timeLimitSeconds: 15,
    );
  }

  List<AssessmentItem> getAllStaticItems() => List.from(_staticPool);
}
