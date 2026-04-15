import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import '../services/gemma_service.dart';
import '../services/assessment_service.dart';
import '../services/screening_logic.dart';
import '../screens/report_screen.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';

class ReadingAssessmentScreen extends StatefulWidget {
  final int userId;
  final Map<String, dynamic> user;
  const ReadingAssessmentScreen({
    super.key,
    required this.userId,
    required this.user,
  });

  @override
  State<ReadingAssessmentScreen> createState() =>
      _ReadingAssessmentScreenState();
}

class _ReadingAssessmentScreenState extends State<ReadingAssessmentScreen> {
  final stt.SpeechToText _speech = stt.SpeechToText();
  bool _isListening = false;
  String _transcript = '';
  bool _isAnalyzing = false;

  final String _targetText = "The quick brown fox jumps over the lazy dog.";

  @override
  void dispose() {
    super.dispose();
  }

  void _listen() async {
    if (!_isListening) {
      bool available = await _speech.initialize();
      if (available) {
        setState(() => _isListening = true);
        _speech.listen(
          onResult: (val) => setState(() {
            _transcript = val.recognizedWords;
          }),
        );
      }
    } else {
      setState(() => _isListening = false);
      _speech.stop();
    }
  }

  void _analyzeResult() async {
    if (_transcript.isEmpty) return;

    setState(() => _isAnalyzing = true);

    String aiInsight = await GemmaService().analyzeReading(
      _targetText,
      _transcript,
    );
    double accuracy = ScreeningLogic.calculateAccuracy(
      _targetText,
      _transcript,
    );
    Map<String, dynamic> errorPatterns = ScreeningLogic.detectErrorPatterns(
      _targetText,
      _transcript,
    );
    Map<String, dynamic> aiResult;

    try {
      aiResult = jsonDecode(aiInsight) as Map<String, dynamic>;
    } catch (_) {
      aiResult = {'qualitative_insight': aiInsight};
    }

    await AssessmentService().saveResult(
      userId: widget.userId,
      moduleType: 'readingFluency',
      accuracy: accuracy,
      fluency: accuracy > 80 ? 10.0 : 5.0,
      errorsJson: jsonEncode({
        'patterns': errorPatterns,
        'ai_result': aiResult,
        'target': _targetText,
        'transcript': _transcript,
      }),
    );

    if (mounted) {
      setState(() => _isAnalyzing = false);
      Navigator.push(
        context,
        buildStandardRoute(
          ReportScreen(userId: widget.userId, user: widget.user),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reading Assessment'),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.darkText,
        elevation: 0,
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFF4F7FC), Color(0xFFEAF2FF), Color(0xFFFDFDFE)],
          ),
        ),
        child: SafeArea(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(28),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF113B95),
                      Color(0xFF2460DD),
                      Color(0xFF0E72A5),
                    ],
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(
                            Icons.record_voice_over_rounded,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Text(
                          'Read aloud',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.9,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      'Say the line naturally and clearly',
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: Colors.white,
                        fontSize: 28,
                        height: 1.05,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Tap the microphone, read the prompt, and let the app analyse the spoken response automatically.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Prompt',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: AppTheme.accentBlue,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: const [
                        _ColorDot(color: Color(0xFF2460DD)),
                        _ColorDot(color: Color(0xFF0E72A5)),
                        _ColorDot(color: Color(0xFF27A96B)),
                        _ColorDot(color: Color(0xFFF4B400)),
                        _ColorDot(color: Color(0xFFE94F37)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(
                      _targetText,
                      textAlign: TextAlign.left,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontSize: 24,
                        height: 1.28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _listen,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: _isListening
                        ? Colors.red.withValues(alpha: 0.08)
                        : AppTheme.accentBlue.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(
                      color: _isListening
                          ? Colors.red.withValues(alpha: 0.22)
                          : AppTheme.accentBlue.withValues(alpha: 0.16),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 88,
                        height: 88,
                        decoration: BoxDecoration(
                          color: _isListening ? Colors.red : AppTheme.accentBlue,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: (_isListening
                                      ? Colors.red
                                      : AppTheme.accentBlue)
                                  .withValues(alpha: 0.28),
                              blurRadius: 24,
                              spreadRadius: 3,
                            ),
                          ],
                        ),
                        child: Icon(
                          _isListening ? Icons.stop_rounded : Icons.mic_rounded,
                          color: Colors.white,
                          size: 42,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        _isListening ? 'Listening...' : 'Tap to recite',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'No typing needed. The transcript is captured automatically.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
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
                      _transcript.isEmpty
                          ? 'The spoken response will appear here.'
                          : _transcript,
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      (_transcript.isNotEmpty && !_isListening && !_isAnalyzing)
                      ? _analyzeResult
                      : null,
                  icon: _isAnalyzing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.analytics_rounded),
                  label: Text(_isAnalyzing ? 'Analyzing...' : 'Analyse speech'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ColorDot extends StatelessWidget {
  final Color color;

  const _ColorDot({required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }
}
