import 'package:flutter/material.dart';
import '../utils/route_transitions.dart';
import 'unified_assessment_screen.dart';

class ClinicalDisclaimerScreen extends StatefulWidget {
  final int userId;
  final Map<String, dynamic> user;

  const ClinicalDisclaimerScreen({
    super.key,
    required this.userId,
    required this.user,
  });

  @override
  State<ClinicalDisclaimerScreen> createState() =>
      _ClinicalDisclaimerScreenState();
}

class _ClinicalDisclaimerScreenState extends State<ClinicalDisclaimerScreen> {
  bool _isChecked = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Clinical Disclaimer')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(32),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.orange.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        size: 42,
                        color: Colors.orange,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      'Screening only, not diagnosis',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'This app supports early screening for potential learning difficulty markers. It does not provide a medical or educational diagnosis.',
                      style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        color: Colors.grey.shade800,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _PolicyCard(
                      title: 'How the results should be used',
                      body:
                          'Outputs are based on clinical screening modules and on-device Gemma analysis. They are best treated as a structured starting point for follow-up conversation and professional review.',
                    ),
                    const SizedBox(height: 12),
                    _PolicyCard(
                      title: 'What diagnosis still requires',
                      body:
                          'A formal diagnosis of Dyslexia, Dysgraphia, or other Specific Learning Disabilities must be carried out by a licensed educational psychologist, pediatrician, or qualified clinical professional.',
                    ),
                    const SizedBox(height: 16),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _isChecked,
                      onChanged: (val) =>
                          setState(() => _isChecked = val ?? false),
                      title: const Text(
                        'I understand and agree to the screening policy.',
                      ),
                      controlAffinity: ListTileControlAffinity.leading,
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: _isChecked
                            ? () => Navigator.pushReplacement(
                                context,
                                buildStandardRoute(
                                  UnifiedAssessmentScreen(
                                    userId: widget.userId,
                                    user: widget.user,
                                  ),
                                ),
                              )
                            : null,
                        child: const Text('Proceed to screening'),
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

class _PolicyCard extends StatelessWidget {
  final String title;
  final String body;

  const _PolicyCard({required this.title, required this.body});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFF),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(body, style: Theme.of(context).textTheme.bodyMedium),
        ],
      ),
    );
  }
}
