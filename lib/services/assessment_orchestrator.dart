import '../services/question_service.dart';

class AssessmentSession {
  final int userId;
  final int age;
  final String grade;
  final List<AssessmentItem> completedItems = [];
  final Map<AssessmentCategory, double> categoryScores = {};
  final Map<AssessmentCategory, List<String>> recentStimuli = {};

  AssessmentSession({
    required this.userId,
    required this.age,
    required this.grade,
  });
}

class AssessmentOrchestrator {
  static final AssessmentOrchestrator _instance =
      AssessmentOrchestrator._internal();
  factory AssessmentOrchestrator() => _instance;
  AssessmentOrchestrator._internal();

  AssessmentSession? _currentSession;

  final Map<AssessmentCategory, int> categoryDifficulties = {};
  int _journeyCap = 16;
  static const int _maxJourneyCap = 24;

  // Initial Queue for all users
  // Expanded Journey for Comprehensive Testing
  final List<AssessmentCategory> _baseJourney = [
    AssessmentCategory.readingFluency,
    AssessmentCategory.visualDiscrimination,
    AssessmentCategory.pseudoword,
    AssessmentCategory.ran,
    AssessmentCategory.morphology,
    AssessmentCategory.workingMemory,
    AssessmentCategory.handwriting,
    AssessmentCategory.attention,
    AssessmentCategory.executiveFunction,
    AssessmentCategory.inference,
    AssessmentCategory.multisensory,
    AssessmentCategory.emotional,
  ];

  List<AssessmentCategory> _activeJourney = [];
  int _currentIndex = 0;

  void startSession(int userId, int age, String grade) {
    _currentSession = AssessmentSession(userId: userId, age: age, grade: grade);
    _currentIndex = 0;
    _activeJourney = List<AssessmentCategory>.from(_baseJourney);
    categoryDifficulties.clear();

    // Set baseline difficulty based on Grade
    int baseline = 1;
    try {
      int g = int.parse(grade);
      if (g >= 5) {
        baseline = 3;
      } else if (g >= 3) {
        baseline = 2;
      }
    } catch (_) {
      baseline = 1;
    }

    _journeyCap = baseline >= 3 ? 20 : baseline == 2 ? 18 : 16;

    for (var cat in AssessmentCategory.values) {
      categoryDifficulties[cat] = baseline;
    }
  }

  AssessmentSession? get currentSession => _currentSession;

  /// Determines the next category based on real-time evaluation
  AssessmentCategory? getNextCategory() {
    if (_currentSession == null) return null;

    if (_currentIndex < _activeJourney.length) {
      return _activeJourney[_currentIndex];
    }

    return null; // Session Complete
  }

  int getDifficultyForCategory(AssessmentCategory category) {
    return categoryDifficulties[category] ?? 1;
  }

  /// Evaluates an attempt and updates the session state
  void reportResult(AssessmentItem item, double score) {
    if (_currentSession == null) return;

    _currentSession!.completedItems.add(item);
    final recentList =
        _currentSession!.recentStimuli.putIfAbsent(item.category, () => []);
    recentList.add(_stimulusSignature(item));
    if (recentList.length > 4) {
      recentList.removeRange(0, recentList.length - 4);
    }

    // Average out category scores
    double currentCatScore =
        _currentSession!.categoryScores[item.category] ?? 0.0;
    int catCount = _currentSession!.completedItems
        .where((i) => i.category == item.category)
        .length;

    _currentSession!.categoryScores[item.category] =
        (currentCatScore * (catCount - 1) + score) / catCount;

    // Difficulty Adjustment
    if (score > 90) {
      // Mastering: Increase difficulty for next encounters of this category
      categoryDifficulties[item.category] =
          (categoryDifficulties[item.category]! + 1).clamp(1, 5);
    } else if (score < 40) {
      // Struggling: Decrease difficulty
      categoryDifficulties[item.category] =
          (categoryDifficulties[item.category]! - 1).clamp(1, 5);
    }

    // Adaptive Branching Logic
    if (score < 60) {
      _handleStruggle(item.category);
    } else {
      _handleMastery(item.category);
    }

    _extendJourneyForPerformance(item.category, score);

    _currentIndex++;
  }

  String _stimulusSignature(AssessmentItem item) {
    final parts = <String>[
      item.missionTitle,
      item.prompt,
    ];
    final content = item.content;
    if (content is Map) {
      final values = content.values.map((value) => value.toString()).toList();
      parts.addAll(values.take(3));
    } else if (content is List) {
      parts.add(content.take(5).map((e) => e.toString()).join(', '));
    } else {
      parts.add(content.toString());
    }
    parts.add(item.expectedOutput.toString());
    return parts
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .join(' | ');
  }

  void _handleStruggle(AssessmentCategory category) {
    // If struggling with Phonics (Pseudowords), immediately investigate Morphology and Syntax
    if (category == AssessmentCategory.pseudoword) {
      _injectCategoryAfterCurrent(AssessmentCategory.morphology);
    }
    // If struggling with Visual Discrimination, check Attention and Working Memory
    if (category == AssessmentCategory.visualDiscrimination) {
      _injectCategoryAfterCurrent(AssessmentCategory.attention);
      _injectCategoryAfterCurrent(AssessmentCategory.workingMemory);
    }
    // High error rate in RAN suggests processing speed bottleneck - check Executive Function
    if (category == AssessmentCategory.ran) {
      _injectCategoryAfterCurrent(AssessmentCategory.executiveFunction);
    }
  }

  void _handleMastery(AssessmentCategory category) {
    // If reading is perfectly fluent, we might increase the complexity of inference later
    if (category == AssessmentCategory.readingFluency) {
      _injectCategoryAfterCurrent(AssessmentCategory.inference);
    }
  }

  void _extendJourneyForPerformance(AssessmentCategory category, double score) {
    if (_activeJourney.isEmpty || _journeyCap >= _maxJourneyCap) return;

    if (score >= 85) {
      _journeyCap = (_journeyCap + 3).clamp(1, _maxJourneyCap);
      _injectCategoryAfterCurrent(_advancedExtensionFor(category));
      return;
    }

    if (score >= 60) {
      _journeyCap = (_journeyCap + 2).clamp(1, _maxJourneyCap);
      _injectCategoryAfterCurrent(_bridgeCategoryFor(category));
      return;
    }

    _journeyCap = (_journeyCap + 3).clamp(1, _maxJourneyCap);
    _injectCategoryAfterCurrent(_supportCategoryFor(category));
  }

  AssessmentCategory _bridgeCategoryFor(AssessmentCategory category) {
    switch (category) {
      case AssessmentCategory.readingFluency:
        return AssessmentCategory.inference;
      case AssessmentCategory.visualDiscrimination:
        return AssessmentCategory.attention;
      case AssessmentCategory.pseudoword:
        return AssessmentCategory.morphology;
      case AssessmentCategory.ran:
        return AssessmentCategory.executiveFunction;
      case AssessmentCategory.morphology:
        return AssessmentCategory.readingFluency;
      case AssessmentCategory.workingMemory:
        return AssessmentCategory.attention;
      case AssessmentCategory.handwriting:
        return AssessmentCategory.multisensory;
      case AssessmentCategory.attention:
        return AssessmentCategory.executiveFunction;
      case AssessmentCategory.executiveFunction:
        return AssessmentCategory.workingMemory;
      case AssessmentCategory.inference:
        return AssessmentCategory.readingFluency;
      case AssessmentCategory.multisensory:
        return AssessmentCategory.handwriting;
      case AssessmentCategory.emotional:
        return AssessmentCategory.inference;
    }
  }

  AssessmentCategory _supportCategoryFor(AssessmentCategory category) {
    switch (category) {
      case AssessmentCategory.readingFluency:
        return AssessmentCategory.pseudoword;
      case AssessmentCategory.visualDiscrimination:
        return AssessmentCategory.attention;
      case AssessmentCategory.pseudoword:
        return AssessmentCategory.readingFluency;
      case AssessmentCategory.ran:
        return AssessmentCategory.attention;
      case AssessmentCategory.morphology:
        return AssessmentCategory.readingFluency;
      case AssessmentCategory.workingMemory:
        return AssessmentCategory.executiveFunction;
      case AssessmentCategory.handwriting:
        return AssessmentCategory.multisensory;
      case AssessmentCategory.attention:
        return AssessmentCategory.workingMemory;
      case AssessmentCategory.executiveFunction:
        return AssessmentCategory.attention;
      case AssessmentCategory.inference:
        return AssessmentCategory.readingFluency;
      case AssessmentCategory.multisensory:
        return AssessmentCategory.handwriting;
      case AssessmentCategory.emotional:
        return AssessmentCategory.attention;
    }
  }

  AssessmentCategory _advancedExtensionFor(AssessmentCategory category) {
    switch (category) {
      case AssessmentCategory.readingFluency:
        return AssessmentCategory.inference;
      case AssessmentCategory.visualDiscrimination:
        return AssessmentCategory.ran;
      case AssessmentCategory.pseudoword:
        return AssessmentCategory.inference;
      case AssessmentCategory.ran:
        return AssessmentCategory.executiveFunction;
      case AssessmentCategory.morphology:
        return AssessmentCategory.inference;
      case AssessmentCategory.workingMemory:
        return AssessmentCategory.executiveFunction;
      case AssessmentCategory.handwriting:
        return AssessmentCategory.visualDiscrimination;
      case AssessmentCategory.attention:
        return AssessmentCategory.executiveFunction;
      case AssessmentCategory.executiveFunction:
        return AssessmentCategory.inference;
      case AssessmentCategory.inference:
        return AssessmentCategory.readingFluency;
      case AssessmentCategory.multisensory:
        return AssessmentCategory.handwriting;
      case AssessmentCategory.emotional:
        return AssessmentCategory.inference;
    }
  }

  void _injectCategoryAfterCurrent(AssessmentCategory category) {
    if (_activeJourney.isEmpty || _activeJourney.length >= _journeyCap) return;

    final insertIndex = (_currentIndex + 1).clamp(0, _activeJourney.length);
    final remaining = _activeJourney.sublist(insertIndex);

    // Avoid double injection in this session's remaining journey.
    if (!remaining.contains(category)) {
      _activeJourney.insert(insertIndex, category);
    }
  }

  bool isFinished() => _currentIndex >= _activeJourney.length;

  double getProgress() {
    if (_activeJourney.isEmpty) return 1.0;
    return _currentIndex / _activeJourney.length;
  }
}
