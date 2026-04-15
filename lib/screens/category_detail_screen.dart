import 'package:flutter/material.dart';

import '../services/question_service.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';
import 'clinical_disclaimer_screen.dart';
import 'standalone_category_assessment_screen.dart';

class CategoryDetailScreen extends StatelessWidget {
  final AssessmentCategory category;
  final Map<String, dynamic> user;
  final int userId;

  const CategoryDetailScreen({
    super.key,
    required this.category,
    required this.user,
    required this.userId,
  });

  static const Map<AssessmentCategory, String> _titles = {
    AssessmentCategory.readingFluency: 'Reading Fluency',
    AssessmentCategory.visualDiscrimination: 'Visual Discrimination',
    AssessmentCategory.pseudoword: 'Pseudoword Decoding',
    AssessmentCategory.ran: 'Rapid Automatic Naming',
    AssessmentCategory.morphology: 'Morphology',
    AssessmentCategory.workingMemory: 'Working Memory',
    AssessmentCategory.handwriting: 'Handwriting',
    AssessmentCategory.attention: 'Attention',
    AssessmentCategory.executiveFunction: 'Executive Function',
    AssessmentCategory.inference: 'Inference',
    AssessmentCategory.multisensory: 'Multisensory',
    AssessmentCategory.emotional: 'Emotional Check-In',
  };

  static const Map<AssessmentCategory, String> _descriptions = {
    AssessmentCategory.readingFluency:
        'Reviews oral reading rate, decoding precision, and consistency under light cognitive load.',
    AssessmentCategory.visualDiscrimination:
        'Observes how accurately the learner distinguishes similar letters, shapes, and symbols.',
    AssessmentCategory.pseudoword:
        'Checks phonological decoding when familiar word recognition can no longer help.',
    AssessmentCategory.ran:
        'Measures the speed of rapidly naming familiar visual stimuli.',
    AssessmentCategory.morphology:
        'Looks at tense, plurality, suffixes, and word-structure awareness.',
    AssessmentCategory.workingMemory:
        'Measures short-term hold-and-recall capacity for brief sequences.',
    AssessmentCategory.handwriting:
        'Observes written output quality, spacing, and reversal tendencies.',
    AssessmentCategory.attention:
        'Evaluates target detection and sustained visual focus.',
    AssessmentCategory.executiveFunction:
        'Assesses sorting, rule-following, and flexible organization.',
    AssessmentCategory.inference:
        'Measures understanding beyond the literal sentence meaning.',
    AssessmentCategory.multisensory:
        'Assesses recall when visual and symbolic cues are combined.',
    AssessmentCategory.emotional:
        'Captures emotional readiness and frustration cues during screening.',
  };

  static const Map<AssessmentCategory, String> _dynamicStatus = {
    AssessmentCategory.pseudoword:
        'Fallback dynamic generation is available now.',
    AssessmentCategory.morphology:
        'Fallback dynamic generation is available now.',
    AssessmentCategory.workingMemory:
        'Fallback dynamic generation is available now.',
    AssessmentCategory.readingFluency:
        'Uses guided reading prompts unless Gemma is loaded.',
    AssessmentCategory.visualDiscrimination: 'Currently uses static templates.',
    AssessmentCategory.ran: 'Currently uses static templates.',
    AssessmentCategory.handwriting: 'Currently uses guided capture flow.',
    AssessmentCategory.attention: 'Currently uses static templates.',
    AssessmentCategory.executiveFunction: 'Currently uses static templates.',
    AssessmentCategory.inference: 'Currently uses static templates.',
    AssessmentCategory.multisensory: 'Currently uses static templates.',
    AssessmentCategory.emotional: 'Currently uses static templates.',
  };

  @override
  Widget build(BuildContext context) {
    final sample = QuestionService().getItemsByCategory(category);
    final title = _titles[category] ?? category.name;
    final description =
        _descriptions[category] ?? 'Assessment module overview.';
    final dynamicStatus =
        _dynamicStatus[category] ?? 'Assessment generation status unavailable.';

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colors.white, Color(0xFFF7FAFF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(28),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Module overview',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: AppTheme.accentBlue,
                      letterSpacing: 1.1,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    description,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 20),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppTheme.accentBlue.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.auto_awesome,
                          color: AppTheme.accentBlue,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            dynamicStatus,
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SectionCard(
              title: 'Sample prompt',
              child: Text(
                sample.prompt,
                style: Theme.of(context).textTheme.bodyLarge,
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Sample task content',
              child: Text(
                _formatValue(sample.content),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'Expected response pattern',
              child: Text(
                _formatValue(sample.expectedOutput),
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  buildStandardRoute(
                    StandaloneCategoryAssessmentScreen(
                      category: category,
                      user: user,
                      userId: userId,
                    ),
                  ),
                );
              },
              icon: const Icon(Icons.rocket_launch),
              label: const Text('Try this module'),
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () {
                Navigator.push(
                  context,
                  buildStandardRoute(
                    ClinicalDisclaimerScreen(userId: userId, user: user),
                  ),
                );
              },
              icon: const Icon(Icons.play_arrow),
              label: const Text('Start full screening'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatValue(dynamic value) {
    if (value is Map) {
      return value.entries
          .map((entry) => '${entry.key}: ${entry.value}')
          .join('\n');
    }
    if (value is List) {
      return value.join(', ');
    }
    return value.toString();
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}
