import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:sld_assistant/services/assessment_service.dart';
import 'package:sld_assistant/services/screening_logic.dart';
import 'package:sld_assistant/screens/report_screen.dart';
import 'package:sld_assistant/utils/app_theme.dart';
import 'package:sld_assistant/utils/route_transitions.dart';

class LetterReversalScreen extends StatefulWidget {
  final int userId;
  final Map<String, dynamic> user;
  const LetterReversalScreen({
    super.key,
    required this.userId,
    required this.user,
  });

  @override
  State<LetterReversalScreen> createState() => _LetterReversalScreenState();
}

class _LetterReversalScreenState extends State<LetterReversalScreen> {
  final List<Map<String, dynamic>> _allTasks = [
    {
      'target': 'b',
      'options': ['b', 'd', 'p', 'q'],
    },
    {
      'target': 'd',
      'options': ['d', 'b', 'q', 'p'],
    },
    {
      'target': 'p',
      'options': ['p', 'q', 'b', 'd'],
    },
    {
      'target': 'q',
      'options': ['q', 'p', 'd', 'b'],
    },
    {
      'target': 'm',
      'options': ['m', 'w', 'n', 'u'],
    },
    {
      'target': 'w',
      'options': ['w', 'm', 'v', 'u'],
    },
  ];

  late List<Map<String, dynamic>> _shuffledTasks;
  int _currentIndex = 0;
  final List<Map<String, dynamic>> _attempts = [];
  bool _isFinished = false;

  @override
  void initState() {
    super.initState();
    _shuffledTasks = List.from(_allTasks)..shuffle();
  }

  void _onOptionSelected(String selected) {
    if (_isFinished) return;

    final target = _shuffledTasks[_currentIndex]['target'];
    _attempts.add({
      'target': target,
      'selected': selected,
      'correct': target == selected,
    });

    if (_currentIndex < _shuffledTasks.length - 1) {
      setState(() {
        _currentIndex++;
      });
    } else {
      setState(() {
        _isFinished = true;
      });
      _saveResults();
    }
  }

  Future<void> _saveResults() async {
    final result = ScreeningLogic.calculateLetterReversalScore(_attempts);

    await AssessmentService().saveResult(
      userId: widget.userId,
      moduleType: 'visualDiscrimination',
      accuracy: result['accuracy'],
      fluency: 0.0, // Not applicable for this task
      errorsJson: jsonEncode({
        'patterns': result['error_patterns'],
        'total': result['total_questions'],
        'correct': result['correct_answers'],
        'ai_result': {
          'qualitative_insight': result['accuracy'] < 70
              ? "Frequent letter reversals detected. Suggests visual processing difficulty."
              : "Visual discrimination skills within normal range for these target letters.",
        },
      }),
    );

    if (mounted) {
      Navigator.pushReplacement(
        context,
        buildStandardRoute(
          ReportScreen(userId: widget.userId, user: widget.user),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_shuffledTasks.isEmpty) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final currentTask = _shuffledTasks[_currentIndex];

    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF7FAFF), Color(0xFFF5F7FB), Color(0xFFEFF7F5)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.96),
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: Colors.grey.shade200),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 24,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.accentBlue.withValues(
                                    alpha: 0.1,
                                  ),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  'Visual discrimination task',
                                  style: Theme.of(context).textTheme.labelLarge
                                      ?.copyWith(
                                        color: AppTheme.accentBlue,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 0.8,
                                      ),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'Task ${_currentIndex + 1}/${_shuffledTasks.length}',
                                style: Theme.of(context).textTheme.labelLarge
                                    ?.copyWith(
                                      color: Colors.grey.shade600,
                                      fontWeight: FontWeight.w700,
                                    ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Text(
                            'Letter identification',
                            style: Theme.of(context).textTheme.headlineSmall
                                ?.copyWith(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w900,
                                ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Select the matching letter from the options below. This checks for letter reversals and visual discrimination accuracy.',
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Colors.grey.shade700,
                                  height: 1.45,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        value: (_currentIndex + 1) / _shuffledTasks.length,
                        backgroundColor: Colors.white,
                        color: AppTheme.accentBlue,
                        minHeight: 10,
                      ),
                    ),
                    const SizedBox(height: 18),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(32),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          Text(
                            'Target letter',
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(
                                  color: AppTheme.accentBlue,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 0.8,
                                ),
                          ),
                          const SizedBox(height: 8),
                          AnimatedSwitcher(
                            duration: const Duration(milliseconds: 220),
                            transitionBuilder: (child, animation) =>
                                FadeTransition(
                                  opacity: animation,
                                  child: ScaleTransition(
                                    scale: animation,
                                    child: child,
                                  ),
                                ),
                            child: Text(
                              currentTask['target'],
                              key: ValueKey(currentTask['target']),
                              style: const TextStyle(
                                fontSize: 100,
                                fontWeight: FontWeight.w900,
                                color: AppTheme.accentBlue,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(32),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: GridView.count(
                          crossAxisCount: 2,
                          mainAxisSpacing: 16,
                          crossAxisSpacing: 16,
                          childAspectRatio: 1.15,
                          children: (currentTask['options'] as List<String>)
                              .map((opt) {
                                return ElevatedButton(
                                  onPressed: () => _onOptionSelected(opt),
                                  style: ElevatedButton.styleFrom(
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(24),
                                    ),
                                    backgroundColor: Colors.white,
                                    foregroundColor: AppTheme.darkText,
                                    elevation: 0,
                                    side: BorderSide(
                                      color: Colors.grey.shade200,
                                    ),
                                  ),
                                  child: Text(
                                    opt,
                                    style: const TextStyle(
                                      fontSize: 58,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                );
                              })
                              .toList(),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Tap the correct letter to continue.',
                      style: TextStyle(
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
