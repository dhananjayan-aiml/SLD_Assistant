import 'package:flutter/material.dart';

import '../../services/gemma_service.dart';
import '../../services/question_service.dart';
import '../../utils/app_theme.dart';
import '../../utils/route_transitions.dart';
import '../category_detail_screen.dart';
import '../clinical_disclaimer_screen.dart';
import '../gemma_setup_screen.dart';
import '../profiles_home_screen.dart';
import '../report_screen.dart';
import '../standalone_category_assessment_screen.dart';

class DashboardScreen extends StatelessWidget {
  final Map<String, dynamic> user;

  static const List<_ModuleAction> _modules = [
    _ModuleAction(
      title: 'Reading Fluency',
      description: 'Oral reading, decoding speed, and accuracy.',
      icon: Icons.menu_book_rounded,
      color: AppTheme.accentBlue,
      category: AssessmentCategory.readingFluency,
    ),
    _ModuleAction(
      title: 'Visual Discrimination',
      description: 'Distinguish similar letters and symbols.',
      icon: Icons.visibility_rounded,
      color: Colors.orange,
      category: AssessmentCategory.visualDiscrimination,
    ),
    _ModuleAction(
      title: 'Pseudoword Decoding',
      description: 'Phonological decoding of unfamiliar words.',
      icon: Icons.record_voice_over_rounded,
      color: Colors.teal,
      category: AssessmentCategory.pseudoword,
    ),
    _ModuleAction(
      title: 'RAN',
      description: 'Rapid naming and processing speed.',
      icon: Icons.speed_rounded,
      color: Colors.redAccent,
      category: AssessmentCategory.ran,
    ),
    _ModuleAction(
      title: 'Morphology',
      description: 'Grammar, word endings, and tense awareness.',
      icon: Icons.translate_rounded,
      color: Colors.indigo,
      category: AssessmentCategory.morphology,
    ),
    _ModuleAction(
      title: 'Working Memory',
      description: 'Hold and recall short sequences.',
      icon: Icons.memory_rounded,
      color: AppTheme.accentGreen,
      category: AssessmentCategory.workingMemory,
    ),
    _ModuleAction(
      title: 'Handwriting',
      description: 'Written output, spacing, and legibility.',
      icon: Icons.edit_note_rounded,
      color: Colors.deepOrange,
      category: AssessmentCategory.handwriting,
    ),
    _ModuleAction(
      title: 'Attention',
      description: 'Sustained focus and target detection.',
      icon: Icons.center_focus_strong_rounded,
      color: Colors.pinkAccent,
      category: AssessmentCategory.attention,
    ),
    _ModuleAction(
      title: 'Executive Function',
      description: 'Sorting, rule switching, and organization.',
      icon: Icons.account_tree_rounded,
      color: Colors.deepPurple,
      category: AssessmentCategory.executiveFunction,
    ),
    _ModuleAction(
      title: 'Inference',
      description: 'Read beyond the literal meaning.',
      icon: Icons.psychology_alt_rounded,
      color: Colors.cyan,
      category: AssessmentCategory.inference,
    ),
    _ModuleAction(
      title: 'Multisensory',
      description: 'Visual pattern and sequence recall.',
      icon: Icons.touch_app_rounded,
      color: Colors.amber,
      category: AssessmentCategory.multisensory,
    ),
    _ModuleAction(
      title: 'Emotional',
      description: 'Mood, readiness, and frustration cues.',
      icon: Icons.sentiment_satisfied_alt_rounded,
      color: Colors.blueGrey,
      category: AssessmentCategory.emotional,
    ),
  ];

  const DashboardScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final userId = user['id'] as int;
    final name = user['name']?.toString() ?? 'Learner';
    final age = user['age']?.toString() ?? '-';
    final grade = user['grade']?.toString() ?? '-';
    final modelReady = GemmaService().isLoaded;

    return Scaffold(
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: 0,
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        elevation: 14,
        selectedItemColor: AppTheme.accentBlue,
        unselectedItemColor: Colors.grey.shade600,
        selectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        unselectedLabelStyle: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
        showUnselectedLabels: true,
        onTap: (index) {
          switch (index) {
            case 1:
              Navigator.push(
                context,
                buildStandardRoute(const ProfilesHomeScreen()),
              );
              break;
            case 2:
              Navigator.push(
                context,
                buildStandardRoute(ReportScreen(userId: userId, user: user)),
              );
              break;
            case 3:
              Navigator.push(
                context,
                buildStandardRoute(const GemmaSetupScreen()),
              );
              break;
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_rounded),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.groups_rounded),
            label: 'Profile',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.analytics_rounded),
            label: 'Reports',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.settings_rounded),
            label: 'AI Settings',
          ),
        ],
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFFF4F7FC),
              Color(0xFFEAF2FF),
              Color(0xFFFDFDFE),
            ],
          ),
        ),
        child: SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
                  child: _HeroPanel(
                    name: name,
                    age: age,
                    grade: grade,
                    onStartClinical: () {
                      Navigator.push(
                        context,
                        buildStandardRoute(
                          ClinicalDisclaimerScreen(
                            userId: userId,
                            user: user,
                          ),
                        ),
                      );
                    },
                    onOpenReports: () {
                      Navigator.push(
                        context,
                        buildStandardRoute(
                          ReportScreen(userId: userId, user: user),
                        ),
                      );
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
                  child: _StatsRow(
                    moduleCount: _modules.length,
                    modelReady: modelReady,
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _SectionHeader(
                  eyebrow: 'Modules',
                  title: 'Choose a screening module',
                  subtitle:
                      'Open a module to screen a learner without leaving the workspace.',
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 28),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 420,
                    mainAxisExtent: 248,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: 16,
                  ),
                  delegate: SliverChildBuilderDelegate((context, index) {
                    final module = _modules[index];
                    return _ModuleCard(
                      module: module,
                      onDetails: () {
                        Navigator.push(
                          context,
                          buildStandardRoute(
                            CategoryDetailScreen(
                              category: module.category,
                              user: user,
                              userId: userId,
                            ),
                          ),
                        );
                      },
                      onStart: () {
                        Navigator.push(
                          context,
                          buildStandardRoute(
                            StandaloneCategoryAssessmentScreen(
                              category: module.category,
                              user: user,
                              userId: userId,
                            ),
                          ),
                        );
                      },
                    );
                  }, childCount: _modules.length),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ModuleAction {
  final String title;
  final String description;
  final IconData icon;
  final Color color;
  final AssessmentCategory category;

  const _ModuleAction({
    required this.title,
    required this.description,
    required this.icon,
    required this.color,
    required this.category,
  });
}

class _HeroPanel extends StatelessWidget {
  final String name;
  final String age;
  final String grade;
  final VoidCallback onStartClinical;
  final VoidCallback onOpenReports;

  const _HeroPanel({
    required this.name,
    required this.age,
    required this.grade,
    required this.onStartClinical,
    required this.onOpenReports,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 560;

        return Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF102A5C),
                Color(0xFF2F6BFF),
                Color(0xFF0E72A5),
              ],
            ),
            boxShadow: [
              BoxShadow(
                color: AppTheme.accentBlue.withValues(alpha: 0.2),
                blurRadius: 24,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.school_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'SLD Assistant',
                          style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Screening workspace',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: 18,
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'Session ready',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                'Welcome ${name.isEmpty ? 'learner' : name}',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontSize: isCompact ? 24 : 26,
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Age $age  •  Grade $grade',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Colors.white.withValues(alpha: 0.9),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  FilledButton(
                    onPressed: onStartClinical,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.accentBlue,
                    ),
                    child: const Text('Start'),
                  ),
                  OutlinedButton(
                    onPressed: onOpenReports,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.4),
                      ),
                    ),
                    child: const Text('Reports'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _StatsRow extends StatelessWidget {
  final int moduleCount;
  final bool modelReady;

  const _StatsRow({required this.moduleCount, required this.modelReady});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isCompact = constraints.maxWidth < 620;
        final cardWidth = isCompact
            ? constraints.maxWidth
            : (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: cardWidth,
              child: _StatChip(
                label: 'Modules',
                value: '$moduleCount',
                icon: Icons.grid_view_rounded,
                tint: AppTheme.accentBlue,
                compact: isCompact,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _StatChip(
                label: 'AI engine',
                value: modelReady ? 'Ready' : 'Not loaded',
                icon: Icons.auto_awesome_rounded,
                tint: modelReady ? AppTheme.accentGreen : Colors.grey,
                compact: isCompact,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatChip extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;
  final bool compact;

  const _StatChip({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
    required this.compact,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: tint.withValues(alpha: 0.14)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: tint, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: compact
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: Theme.of(context).textTheme.bodySmall),
                      const SizedBox(height: 4),
                      Text(
                        value,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String subtitle;

  const _SectionHeader({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 10, 24, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            eyebrow.toUpperCase(),
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: AppTheme.accentBlue,
              letterSpacing: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            title,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 26,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            subtitle,
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }
}

class _ModuleCard extends StatelessWidget {
  final _ModuleAction module;
  final VoidCallback onDetails;
  final VoidCallback onStart;

  const _ModuleCard({
    required this.module,
    required this.onDetails,
    required this.onStart,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onDetails,
          borderRadius: BorderRadius.circular(24),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: module.color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(module.icon, color: module.color, size: 24),
                    ),
                    const Spacer(),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.grey.shade400,
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  module.title,
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  module.description,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
                ),
                const Spacer(),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton(
                      onPressed: onDetails,
                      child: const Text('Preview'),
                    ),
                    ElevatedButton(
                      onPressed: onStart,
                      child: const Text('Start'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
