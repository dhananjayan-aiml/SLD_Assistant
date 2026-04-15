import 'dart:math';

class ScreeningLogic {
  static String normalizeText(String input) {
    return input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  /// Calculates accuracy using Levenshtein distance normalized by length
  static double calculateAccuracy(String expected, String actual) {
    if (expected.isEmpty || actual.isEmpty) return 0.0;
    final normalizedExpected = normalizeText(expected);
    final normalizedActual = normalizeText(actual);
    if (normalizedExpected.isEmpty || normalizedActual.isEmpty) return 0.0;

    int distance = _levenshtein(normalizedExpected, normalizedActual);
    double accuracy = (1 - (distance / normalizedExpected.length)) * 100;
    return accuracy.clamp(0, 100);
  }

  static double calculateRanSpeed(int itemCount, double seconds) {
    if (seconds <= 0) return 0.0;
    return itemCount / seconds; // Items per second
  }

  static double calculateRanAccuracy(String expected, String actual) {
    // For RAN, we care about misses or naming errors
    List<String> e = expected
        .split(',')
        .map((s) => s.trim().toLowerCase())
        .toList();
    List<String> a = actual
        .split(',')
        .map((s) => s.trim().toLowerCase())
        .toList();

    int matches = 0;
    for (var item in a) {
      if (e.contains(item)) matches++;
    }
    return (matches / e.length * 100).clamp(0, 100);
  }

  static int _levenshtein(String s, String t) {
    if (s == t) return 0;
    if (s.isEmpty) return t.length;
    if (t.isEmpty) return s.length;

    List<int> v0 = List<int>.generate(t.length + 1, (i) => i);
    List<int> v1 = List<int>.filled(t.length + 1, 0);

    for (int i = 0; i < s.length; i++) {
      v1[0] = i + 1;
      for (int j = 0; j < t.length; j++) {
        int cost = (s[i] == t[j]) ? 0 : 1;
        v1[j + 1] = min(v1[j] + 1, min(v0[j + 1] + 1, v0[j] + cost));
      }
      for (int j = 0; j < v0.length; j++) {
        v0[j] = v1[j];
      }
    }
    return v0[t.length];
  }

  static Map<String, dynamic> detectErrorPatterns(
    String original,
    String transcribed,
  ) {
    final normalizedOriginal = normalizeText(original);
    final normalizedTranscribed = normalizeText(transcribed);
    final List<String> origWords = normalizedOriginal.isEmpty
        ? <String>[]
        : normalizedOriginal.split(' ');
    final List<String> transWords = normalizedTranscribed.isEmpty
        ? <String>[]
        : normalizedTranscribed.split(' ');

    final List<String> omissions = [];
    for (var word in origWords) {
      if (!transWords.contains(word)) {
        omissions.add(word);
      }
    }

    final List<String> insertions = [];
    for (var word in transWords) {
      if (!origWords.contains(word)) {
        insertions.add(word);
      }
    }

    final int sharedWordCount = origWords.where(transWords.contains).length;
    final double wordAccuracy = origWords.isEmpty
        ? 0.0
        : (sharedWordCount / origWords.length * 100).clamp(0, 100);

    return {
      'omission_count': omissions.length,
      'omitted_words': omissions,
      'insertion_count': insertions.length,
      'inserted_words': insertions,
      'total_original_words': origWords.length,
      'total_transcribed_words': transWords.length,
      'matched_word_count': sharedWordCount,
      'word_accuracy': double.parse(wordAccuracy.toStringAsFixed(2)),
    };
  }

  static Map<String, dynamic> buildDeterministicAiSummary({
    required String expected,
    required String actual,
    required String clinicalCues,
    required String retrievedContext,
  }) {
    final accuracy = calculateAccuracy(expected, actual);
    final patterns = detectErrorPatterns(expected, actual);
    final omissionCount = patterns['omission_count'] as int? ?? 0;
    final insertionCount = patterns['insertion_count'] as int? ?? 0;
    final matchedWordCount = patterns['matched_word_count'] as int? ?? 0;
    final totalWords = patterns['total_original_words'] as int? ?? 0;

    final String riskLevel;
    if (accuracy < 50) {
      riskLevel = 'High';
    } else if (accuracy < 80) {
      riskLevel = 'Medium';
    } else {
      riskLevel = 'Low';
    }

    final qualitativeInsight = accuracy >= 90
        ? 'Performance was close to the target with only minor deviation.'
        : accuracy >= 70
        ? 'Performance showed partial success, with errors that may reflect inconsistency in $clinicalCues.'
        : 'Performance showed clear breakdowns relative to the target and deserves closer follow-up for $clinicalCues.';

    return {
      'analysis': {
        'error_types': [
          if (omissionCount > 0) 'Omissions',
          if (insertionCount > 0) 'Insertions',
          if (omissionCount == 0 && insertionCount == 0 && accuracy < 100)
            'Substitutions',
        ],
        'reasoning':
            'Deterministic fallback analysis compared the learner response against the expected target. '
            'Matched $matchedWordCount of $totalWords target words, with $omissionCount omissions and '
            '$insertionCount insertions. Reference context: ${retrievedContext.substring(0, min(140, retrievedContext.length))}.',
      },
      'scores': {
        'accuracy_percentage': double.parse(accuracy.toStringAsFixed(2)),
        'risk_level': riskLevel,
        'screening_level': _screeningLevelLabel(accuracy),
      },
      'qualitative_insight': qualitativeInsight,
      'recommendation': _moduleRecommendation(clinicalCues, accuracy),
      'action_plan': _actionPlanFor(clinicalCues, accuracy),
      'patterns': patterns,
    };
  }

  static Map<String, dynamic> buildMultimodalDeterministicSummary({
    required String expected,
    required String actual,
    required String clinicalCues,
    required String retrievedContext,
    required bool imageCaptured,
    required String modalityLabel,
  }) {
    final accuracy = calculateAccuracy(expected, actual);
    final patterns = detectErrorPatterns(expected, actual);
    final confidence = imageCaptured ? 0.72 : 0.55;

    final qualitativeInsight = accuracy >= 90
        ? 'The learner showed strong performance in the $modalityLabel task with close visual-text alignment.'
        : accuracy >= 70
        ? 'The learner completed the $modalityLabel task with moderate inconsistency; some visual or transcription cues suggest follow-up practice.'
        : 'The $modalityLabel response showed clear breakdowns, including visual or transcription mismatch, and should be reviewed more closely.';

    final recommendation = accuracy >= 80
        ? 'Continue with slightly harder items to build automaticity.'
        : 'Repeat with guided practice and a shorter stimulus set.';

    return {
      'analysis': {
        'error_types': [
          if ((patterns['omission_count'] as int? ?? 0) > 0) 'Omissions',
          if ((patterns['insertion_count'] as int? ?? 0) > 0) 'Insertions',
          if (imageCaptured) 'Visual-motor evidence captured',
        ],
        'reasoning':
            'Deterministic multimodal fallback compared the expected response with the transcription and noted that image evidence was captured for the $modalityLabel task. Reference context: ${retrievedContext.substring(0, min(140, retrievedContext.length))}.',
        'evidence': [
          'Expected text: $expected',
          'Actual transcription: $actual',
        ],
      },
      'scores': {
        'accuracy_percentage': double.parse(accuracy.toStringAsFixed(2)),
        'risk_level': accuracy < 50
            ? 'High'
            : accuracy < 80
            ? 'Medium'
            : 'Low',
        'confidence': double.parse(confidence.toStringAsFixed(2)),
        'screening_level': _screeningLevelLabel(accuracy),
      },
      'qualitative_insight': qualitativeInsight,
      'recommendation': recommendation,
      'action_plan': _actionPlanFor(modalityLabel, accuracy, multimodal: true),
      'patterns': patterns,
      'multimodal': {
        'image_captured': imageCaptured,
        'modality': modalityLabel,
      },
    };
  }

  static Map<String, dynamic> calculateLetterReversalScore(
    List<Map<String, dynamic>> attempts,
  ) {
    int total = attempts.length;
    int correct = attempts.where((a) => a['correct'] == true).length;
    double accuracy = total > 0 ? (correct / total) * 100 : 0.0;

    Map<String, int> reversals = {};
    for (var attempt in attempts) {
      if (attempt['correct'] == false) {
        String key = "${attempt['target']}_as_${attempt['selected']}";
        reversals[key] = (reversals[key] ?? 0) + 1;
      }
    }

    return {
      'accuracy': double.parse(accuracy.toStringAsFixed(2)),
      'total_questions': total,
      'correct_answers': correct,
      'error_patterns': reversals,
    };
  }

  static Map<String, dynamic> calculateRanScore(
    int totalSeconds,
    int itemsCount,
    int errors,
  ) {
    double itemsPerSecond = itemsCount / totalSeconds;
    double accuracy = ((itemsCount - errors) / itemsCount) * 100;

    return {
      'total_time_seconds': totalSeconds,
      'items_per_second': double.parse(itemsPerSecond.toStringAsFixed(2)),
      'accuracy': double.parse(accuracy.toStringAsFixed(2)),
      'error_count': errors,
    };
  }

  static double calculatePseudowordScore(String target, String transcribed) {
    return calculateAccuracy(target, transcribed);
  }

  static String _screeningLevelLabel(double accuracy) {
    if (accuracy < 50) return 'High concern';
    if (accuracy < 80) return 'Monitor';
    return 'Typical range';
  }

  static String _moduleRecommendation(String focus, double accuracy) {
    final normalized = focus.toLowerCase();
    if (normalized.contains('reading') || normalized.contains('phon') || normalized.contains('pseudo')) {
      return accuracy >= 80
          ? 'Move to slightly denser decoding and oral reading items.'
          : 'Repeat short decoding items with phonics support and smaller sets.';
    }
    if (normalized.contains('handwriting') || normalized.contains('writing')) {
      return accuracy >= 80
          ? 'Increase copying speed slightly to confirm stability.'
          : 'Use tracing, spacing cues, and short copying tasks before retesting.';
    }
    if (normalized.contains('visual') || normalized.contains('ran')) {
      return accuracy >= 80
          ? 'Use denser visual scan sets and faster naming rounds.'
          : 'Use fewer items per round and focused visual scan practice.';
    }
    if (normalized.contains('attention') ||
        normalized.contains('memory') ||
        normalized.contains('executive') ||
        normalized.contains('multisensory')) {
      return accuracy >= 80
          ? 'Add one more rule or one extra item to confirm stability.'
          : 'Keep tasks brief, structured, and chunked with immediate feedback.';
    }
    if (normalized.contains('inference') || normalized.contains('morph')) {
      return accuracy >= 80
          ? 'Increase language complexity to confirm transfer.'
          : 'Use shorter language tasks with explicit clues and guided support.';
    }
    return accuracy >= 80
        ? 'Continue with slightly harder tasks to confirm consistency.'
        : 'Repeat with guided practice and a smaller stimulus set.';
  }

  static List<String> _actionPlanFor(
    String focus,
    double accuracy, {
    bool multimodal = false,
  }) {
    final normalized = focus.toLowerCase();
    final steps = <String>[];

    if (normalized.contains('reading') || normalized.contains('phon') || normalized.contains('pseudo')) {
      steps.add('Retest with a fresh decoding item that changes the sound pattern.');
      steps.add('Use oral reading or chunk building instead of the same prompt shape.');
      steps.add(
        accuracy >= 80
            ? 'Increase complexity gradually to confirm automaticity.'
            : 'Keep the next item shorter and more guided.',
      );
      return steps;
    }

    if (normalized.contains('handwriting') || normalized.contains('writing')) {
      steps.add('Use a new copy sentence with different letter shapes and spacing.');
      steps.add('Check line use, size control, and letter formation on the next pass.');
      steps.add(
        multimodal
            ? 'Review the image and transcription together for visual-motor mismatch.'
            : 'Retest with tracing or guided copying before a longer sample.',
      );
      return steps;
    }

    if (normalized.contains('visual') || normalized.contains('ran')) {
      steps.add('Switch to a new symbol set or naming set to avoid repetition.');
      steps.add('Keep the round brief, then increase density only if accuracy stays stable.');
      steps.add(
        accuracy >= 80
            ? 'Move to denser stimuli for a confirmation round.'
            : 'Use fewer items and clearer scan cues on the next attempt.',
      );
      return steps;
    }

    if (normalized.contains('attention') ||
        normalized.contains('memory') ||
        normalized.contains('executive') ||
        normalized.contains('multisensory')) {
      steps.add('Present one rule at a time and check whether the learner holds it.');
      steps.add('Add one fresh step or one more item to verify stability.');
      steps.add(
        accuracy >= 80
            ? 'Increase the challenge slightly to confirm carryover.'
            : 'Keep the next task short and chunked with immediate feedback.',
      );
      return steps;
    }

    if (normalized.contains('inference') || normalized.contains('morph')) {
      steps.add('Use a new short language item with a different clue structure.');
      steps.add('Ask for the answer after a fresh passage or sentence review.');
      steps.add(
        accuracy >= 80
            ? 'Move to a more complex language item to confirm transfer.'
            : 'Keep the next item guided and visually clear.',
      );
      return steps;
    }

    steps.add('Retest with a fresh stimulus that changes the item shape.');
    steps.add('Keep the next task short, clear, and age-appropriate.');
    steps.add(
      accuracy >= 80
          ? 'Increase difficulty slightly to confirm consistency.'
          : 'Use a smaller stimulus set and more guided support.',
    );
    return steps;
  }
}
