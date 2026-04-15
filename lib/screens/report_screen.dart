import 'dart:convert';
import 'package:flutter/material.dart';

import '../models/assessment_result.dart';
import '../screens/dashboard/dashboard_screen.dart';
import '../services/activity_service.dart';
import '../services/assessment_service.dart';
import '../services/report_export_service.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';

class ReportScreen extends StatefulWidget {
  final int userId;
  final Map<String, dynamic> user;

  const ReportScreen({super.key, required this.userId, required this.user});

  @override
  State<ReportScreen> createState() => _ReportScreenState();
}

class _ReportScreenState extends State<ReportScreen> {
  late Future<List<AssessmentResultModel>> _resultsFuture;
  int _activeTab = 0;

  @override
  void initState() {
    super.initState();
    _loadResults();
  }

  void _loadResults() {
    setState(() {
      _resultsFuture = AssessmentService().getResultsForUser(widget.userId);
    });
  }

  @override
  Widget build(BuildContext context) {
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
          child: FutureBuilder<List<AssessmentResultModel>>(
            future: _resultsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return _EmptyReportState(onBack: _backToDashboard);
              }

              final results = snapshot.data!;
              return CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                      child: _HeaderCard(
                        name: widget.user['name']?.toString() ?? 'Learner',
                        onRetake: _confirmRetake,
                        onExport: () async {
                          final results = await _resultsFuture;
                          if (!context.mounted) return;
                          await ReportExportService.exportToPdf(
                            context,
                            results,
                          );
                        },
                        onBack: _backToDashboard,
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: _OverviewStrip(results: results),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                      child: _SegmentedTabs(
                        activeTab: _activeTab,
                        onChanged: (index) =>
                            setState(() => _activeTab = index),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 220),
                        child: _activeTab == 0
                            ? _AnalysisView(results: results)
                            : _ActionPlanView(results: results),
                      ),
                    ),
                  ),
                  const SliverToBoxAdapter(child: SizedBox(height: 32)),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  void _confirmRetake() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Retake Assessment?'),
        content: const Text(
          'This will return you to the dashboard so you can start a fresh screening run.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.of(context).pushAndRemoveUntil(
                buildStandardRoute(DashboardScreen(user: widget.user)),
                (route) => false,
              );
            },
            child: const Text('Retake'),
          ),
        ],
      ),
    );
  }

  void _backToDashboard() {
    Navigator.of(context).pushAndRemoveUntil(
      buildStandardRoute(DashboardScreen(user: widget.user)),
      (route) => false,
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final String name;
  final VoidCallback onRetake;
  final VoidCallback onExport;
  final VoidCallback onBack;

  const _HeaderCard({
    required this.name,
    required this.onRetake,
    required this.onExport,
    required this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0F2A5A), Color(0xFF2460DD), Color(0xFF19A1A5)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(32),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2460DD).withValues(alpha: 0.18),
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
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.analytics_rounded,
                  color: Colors.white,
                  size: 30,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Clinical summary',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.84),
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.1,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                tooltip: 'Back to dashboard',
              ),
            ],
          ),
          const SizedBox(height: 18),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Text(
              'Clinical review ready',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.92),
                fontSize: 12,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.4,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Screening data, AI notes, and recommended next steps are grouped below for faster review.',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.88),
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 18),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              ElevatedButton.icon(
                onPressed: onExport,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: AppTheme.accentBlue,
                ),
                icon: const Icon(Icons.print_rounded),
                label: const Text('Export summary'),
              ),
              OutlinedButton.icon(
                onPressed: onRetake,
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.35)),
                ),
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Retake'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OverviewStrip extends StatelessWidget {
  final List<AssessmentResultModel> results;

  const _OverviewStrip({required this.results});

  @override
  Widget build(BuildContext context) {
    final avgAccuracy =
        results.map((e) => e.accuracy).reduce((a, b) => a + b) / results.length;
    final riskLabel = avgAccuracy < 60
        ? 'High'
        : avgAccuracy < 80
        ? 'Moderate'
        : 'Low';

    final riskColor = avgAccuracy < 60
        ? Colors.red
        : avgAccuracy < 80
        ? Colors.orange
        : Colors.green;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = constraints.maxWidth < 720
            ? constraints.maxWidth
            : (constraints.maxWidth - 24) / 3;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            SizedBox(
              width: cardWidth,
              child: _OverviewCard(
                label: 'Mean accuracy',
                value: '${avgAccuracy.toStringAsFixed(0)}%',
                icon: Icons.show_chart_rounded,
                tint: AppTheme.accentBlue,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _OverviewCard(
                label: 'Modules reviewed',
                value: '${results.length}',
                icon: Icons.grid_view_rounded,
                tint: AppTheme.accentGreen,
              ),
            ),
            SizedBox(
              width: cardWidth,
              child: _OverviewCard(
                label: 'Screening level',
                value: riskLabel,
                icon: Icons.shield_rounded,
                tint: riskColor,
              ),
            ),
          ],
        );
      },
    );
  }
}

class _OverviewCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color tint;

  const _OverviewCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.white,
            tint.withValues(alpha: 0.04),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: tint.withValues(alpha: 0.14)),
        boxShadow: [
          BoxShadow(
            color: tint.withValues(alpha: 0.05),
            blurRadius: 16,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, color: tint),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: tint,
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

class _SegmentedTabs extends StatelessWidget {
  final int activeTab;
  final ValueChanged<int> onChanged;

  const _SegmentedTabs({required this.activeTab, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: _TabButton(
              label: 'Analysis',
              icon: Icons.analytics_rounded,
              selected: activeTab == 0,
              onTap: () => onChanged(0),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _TabButton(
              label: 'Action plan',
              icon: Icons.auto_awesome_rounded,
              selected: activeTab == 1,
              onTap: () => onChanged(1),
            ),
          ),
        ],
      ),
    );
  }
}

class _TabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _TabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppTheme.accentBlue : Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : Colors.grey.shade700,
              ),
              const SizedBox(width: 8),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : Colors.grey.shade800,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AnalysisView extends StatelessWidget {
  final List<AssessmentResultModel> results;

  const _AnalysisView({required this.results});

  @override
  Widget build(BuildContext context) {
      return Container(
        key: const ValueKey('analysis'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Clinical clusters',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          _ClusterGrid(results: results),
          const SizedBox(height: 28),
          Text(
            'Module log',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 12),
          ...results.map(_ResultCard.new),
        ],
      ),
    );
  }
}

class _ActionPlanView extends StatelessWidget {
  final List<AssessmentResultModel> results;

  const _ActionPlanView({required this.results});

  @override
  Widget build(BuildContext context) {
    final literacyResults = _lowScoringResults(results, [
      'readingFluency',
      'pseudoword',
      'morphology',
    ]);
    final visualResults = _lowScoringResults(results, [
      'visualDiscrimination',
      'ran',
      'handwriting',
    ]);
    final executiveResults = _lowScoringResults(results, [
      'workingMemory',
      'attention',
      'executiveFunction',
      'multisensory',
      'inference',
    ]);

      return Container(
        key: const ValueKey('action'),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: Colors.grey.shade200),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Recommended supports',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Targeted practice areas based on completed screening modules.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
          ),
          const SizedBox(height: 18),
          if (literacyResults.isNotEmpty)
            _ActivitySection(title: 'Literacy cluster'),
          if (visualResults.isNotEmpty)
            _ActivitySection(title: 'Visual and motor cluster'),
          if (executiveResults.isNotEmpty)
            _ActivitySection(title: 'Executive cluster'),
          if (literacyResults.isEmpty &&
              visualResults.isEmpty &&
              executiveResults.isEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: const Color(0xFFF7FAFF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'No high-priority intervention areas were flagged yet. Continue screening or practice before reviewing again.',
              ),
            ),
        ],
      ),
    );
  }
}

class _ClusterGrid extends StatelessWidget {
  final List<AssessmentResultModel> results;

  const _ClusterGrid({required this.results});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _ClusterCard(
          title: 'Literacy',
          modules: const ['readingFluency', 'pseudoword', 'morphology'],
          allResults: results,
          icon: Icons.menu_book_rounded,
          color: AppTheme.accentBlue,
        ),
        const SizedBox(height: 12),
        _ClusterCard(
          title: 'Visual and motor',
          modules: const ['visualDiscrimination', 'ran', 'handwriting'],
          allResults: results,
          icon: Icons.visibility_rounded,
          color: Colors.orange,
        ),
        const SizedBox(height: 12),
        _ClusterCard(
          title: 'Executive',
          modules: const [
            'workingMemory',
            'attention',
            'executiveFunction',
            'multisensory',
            'inference',
          ],
          allResults: results,
          icon: Icons.psychology_alt_rounded,
          color: Colors.deepPurple,
        ),
      ],
    );
  }
}

class _ClusterCard extends StatelessWidget {
  final String title;
  final List<String> modules;
  final List<AssessmentResultModel> allResults;
  final IconData icon;
  final Color color;

  const _ClusterCard({
    required this.title,
    required this.modules,
    required this.allResults,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final clusterResults = allResults
        .where(
          (r) => modules.any((module) => _matchesModule(r.moduleType, module)),
        )
        .toList();
    final score = clusterResults.isEmpty
        ? 0.0
        : clusterResults.map((e) => e.accuracy).reduce((a, b) => a + b) /
              clusterResults.length;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF7FAFF),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(icon, color: color, size: 28),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    Text(
                      '${clusterResults.length} modules completed',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '${score.toInt()}%',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: color,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: score / 100,
            color: color,
            backgroundColor: color.withValues(alpha: 0.1),
            minHeight: 8,
          ),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  final AssessmentResultModel result;

  const _ResultCard(this.result);

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => _showDetailDialog(context, result),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: AppTheme.accentBlue.withValues(alpha: 0.1),
                child: Icon(
                  result.moduleType.toLowerCase().contains('reading')
                      ? Icons.menu_book
                      : Icons.science,
                  color: AppTheme.accentBlue,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _formatModuleName(result.moduleType),
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Accuracy ${result.accuracy.toInt()}% · ${_formatDate(result.date)}',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }

  void _showDetailDialog(BuildContext context, AssessmentResultModel result) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${result.moduleType.toUpperCase()} analysis'),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _infoTile('Raw accuracy', '${result.accuracy}%'),
              _infoTile('Time taken', '${result.fluencyScore}s'),
              const Divider(height: 28),
              const Text(
                'Clinical insight',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 8),
              Builder(
                builder: (context) {
                  final aiResult = _extractAiResult(result);
                  if (aiResult == null) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Data pending AI analysis...'),
                        const SizedBox(height: 12),
                        _insightCard(
                          title: 'Derived insight',
                          text: _derivedInsight(result),
                        ),
                        const SizedBox(height: 12),
                        _insightCard(
                          title: 'Recommended next step',
                          text: _derivedRecommendation(result),
                        ),
                        _insightCard(
                          title: 'Action plan',
                          text: _formatActionPlan(aiResult?['action_plan']),
                        ),
                      ],
                    );
                  }

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.accentBlue.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          aiResult['qualitative_insight']?.toString() ?? 'N/A',
                        ),
                      ),
                      const SizedBox(height: 12),
                      Builder(
                        builder: (context) {
                          final rawRecommendation = aiResult['recommendation']
                              ?.toString()
                              .trim();
                          final recommendation = rawRecommendation != null &&
                                  rawRecommendation.isNotEmpty
                              ? rawRecommendation
                              : _derivedRecommendation(result);
                          return _insightCard(
                            title: 'AI recommendation',
                            text: recommendation,
                          );
                        },
                      ),
                      _insightCard(
                        title: 'Reasoning pathway',
                        text:
                            aiResult['analysis']?['reasoning']?.toString() ??
                            'N/A',
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _infoTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: Colors.grey)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Map<String, dynamic>? _extractAiResult(AssessmentResultModel result) {
    final direct = result.errors['ai_result'];
    if (direct is Map<String, dynamic>) return direct;
    if (direct is Map) return Map<String, dynamic>.from(direct);
    if (direct is String && direct.isNotEmpty) {
      final parsed = _tryParseJsonMap(direct);
      if (parsed != null) return parsed;
      return _fallbackAiResult(result);
    }

    final legacy = result.errors['ai_insight'];
    if (legacy is Map<String, dynamic>) return legacy;
    if (legacy is Map) return Map<String, dynamic>.from(legacy);
    if (legacy is String && legacy.isNotEmpty) {
      final parsed = _tryParseJsonMap(legacy);
      if (parsed != null) return parsed;
      return _fallbackAiResult(result);
    }

    return _fallbackAiResult(result);
  }

  Map<String, dynamic>? _tryParseJsonMap(String raw) {
    try {
      final payload = _extractJsonObject(raw);
      if (payload == null) return null;
      final decoded = jsonDecode(payload);
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
    return null;
  }

  String? _extractJsonObject(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final start = trimmed.indexOf('{');
    final end = trimmed.lastIndexOf('}');
    if (start >= 0 && end > start) {
      return trimmed.substring(start, end + 1);
    }
    return null;
  }

  Map<String, dynamic> _fallbackAiResult(AssessmentResultModel result) {
    final accuracy = result.accuracy;
    final riskLevel = accuracy < 50
        ? 'High'
        : accuracy < 80
        ? 'Medium'
        : 'Low';
    return {
      'analysis': {
        'error_types': <String>[],
        'reasoning':
            'Stored screening metrics were normalized into a structured AI summary.',
        'evidence': [
          'Module: ${_formatModuleName(result.moduleType)}',
          'Accuracy: ${accuracy.toStringAsFixed(1)}%',
        ],
      },
      'scores': {
        'accuracy_percentage': double.parse(accuracy.toStringAsFixed(2)),
        'risk_level': riskLevel,
        'confidence': accuracy >= 80 ? 0.75 : 0.6,
        'screening_level': accuracy < 50
            ? 'High concern'
            : accuracy < 80
            ? 'Monitor'
            : 'Typical range',
      },
      'qualitative_insight': _derivedInsight(result),
      'recommendation': _derivedRecommendation(result),
      'action_plan': _actionPlanFor(result),
    };
  }

  List<String> _actionPlanFor(AssessmentResultModel result) {
    final module = result.moduleType.toLowerCase();
    final accuracy = result.accuracy;
    if (module.contains('reading') || module.contains('pseudoword')) {
      return [
        'Repeat with a fresh decoding item that changes the sound pattern.',
        'Use oral reading or chunk-building rather than the same prompt shape.',
        accuracy >= 80
            ? 'Increase complexity slightly to confirm automaticity.'
            : 'Keep the next item short and more guided.',
      ];
    }
    if (module.contains('handwriting') || module.contains('writing')) {
      return [
        'Use a new copy sentence with different letter shapes.',
        'Check spacing, line use, and letter formation on the next pass.',
        accuracy >= 80
            ? 'Increase copy speed slightly to confirm stability.'
            : 'Retest with tracing or guided copying first.',
      ];
    }
    if (module.contains('visual') || module.contains('ran')) {
      return [
        'Switch to a new symbol or naming set to avoid repetition.',
        'Keep the round brief, then increase density only if stable.',
        accuracy >= 80
            ? 'Move to a denser confirmation round.'
            : 'Use fewer items and clearer scan cues.',
      ];
    }
    if (module.contains('attention') ||
        module.contains('memory') ||
        module.contains('executive')) {
      return [
        'Present one rule at a time and check whether it is retained.',
        'Add one fresh step or one more item to verify stability.',
        accuracy >= 80
            ? 'Increase the challenge slightly to confirm carryover.'
            : 'Keep the next task short and chunked.',
      ];
    }
    if (module.contains('inference') || module.contains('morph')) {
      return [
        'Use a new language item with a different clue structure.',
        'Ask for the answer after a fresh passage or sentence review.',
        accuracy >= 80
            ? 'Move to a more complex item to confirm transfer.'
            : 'Keep the next item guided and visually clear.',
      ];
    }
    return [
      'Retest with a fresh stimulus that changes the item shape.',
      'Keep the next task short, clear, and age-appropriate.',
      accuracy >= 80
          ? 'Increase difficulty slightly to confirm consistency.'
          : 'Use a smaller stimulus set with more guided support.',
    ];
  }

  String _derivedInsight(AssessmentResultModel result) {
    final accuracy = result.accuracy;
    final label = _formatModuleName(result.moduleType);
    if (accuracy >= 90) {
      return '$label is a relative strength with stable performance.';
    }
    if (accuracy >= 75) {
      return '$label is partially stable, but the learner still shows some inconsistency.';
    }
    return '$label shows a meaningful drop in control and needs targeted follow-up.';
  }

  String _derivedRecommendation(AssessmentResultModel result) {
    final module = result.moduleType.toLowerCase();
    final accuracy = result.accuracy;

    if (module.contains('reading') || module.contains('pseudoword')) {
      return accuracy >= 80
          ? 'Increase decoding difficulty slightly to confirm automaticity.'
          : 'Repeat short decoding items with sound blending and oral reading support.';
    }
    if (module.contains('handwriting') || module.contains('writing')) {
      return accuracy >= 80
          ? 'Use a slightly faster copy task to confirm stability.'
          : 'Use tracing, spacing cues, and short copy tasks before retesting.';
    }
    if (module.contains('visual') || module.contains('ran')) {
      return accuracy >= 80
          ? 'Move to denser stimuli and keep the pace brisk.'
          : 'Use smaller item sets and focused visual scan practice.';
    }
    if (module.contains('attention') ||
        module.contains('memory') ||
        module.contains('executive')) {
      return accuracy >= 80
          ? 'Add one more rule or one more item to verify stability.'
          : 'Keep tasks brief, structured, and chunked with immediate feedback.';
    }
    if (module.contains('morphology') || module.contains('inference')) {
      return accuracy >= 80
          ? 'Push to more complex language items to check transfer.'
          : 'Use explicit vocabulary support and guided completion tasks.';
    }
    return accuracy >= 80
        ? 'Continue with a slightly harder version of the task.'
        : 'Repeat with a smaller response set and clearer prompts.';
  }

  String _formatActionPlan(dynamic actionPlan) {
    if (actionPlan is List) {
      final items = actionPlan
          .map((item) => item.toString().trim())
          .where((item) => item.isNotEmpty)
          .toList();
      if (items.isNotEmpty) {
        return items.map((item) => '• $item').join('\n');
      }
    }
    if (actionPlan is String && actionPlan.trim().isNotEmpty) {
      return actionPlan.trim();
    }
    return 'Repeat with a fresh stimulus, then step difficulty up only if the response stays stable.';
  }

  Widget _insightCard({required String title, required String text}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppTheme.accentBlue.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: Colors.grey,
            ),
          ),
          const SizedBox(height: 6),
          Text(text, style: const TextStyle(fontSize: 12)),
        ],
      ),
    );
  }

  static String _formatModuleName(String moduleType) {
    final withSpaces = moduleType
        .replaceAll('_', ' ')
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (match) => '${match.group(1)} ${match.group(2)}',
        );

    return withSpaces
        .split(' ')
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1))
        .join(' ');
  }

  static String _formatDate(DateTime? date) {
    if (date == null) return 'Unknown date';
    final normalized = date.toLocal();
    final month = normalized.month.toString().padLeft(2, '0');
    final day = normalized.day.toString().padLeft(2, '0');
    return '${normalized.year}-$month-$day';
  }
}

List<AssessmentResultModel> _lowScoringResults(
  List<AssessmentResultModel> results,
  List<String> modules,
) {
  return results
      .where(
        (result) =>
            modules.any(
              (module) => _matchesModule(result.moduleType, module),
            ) &&
            result.accuracy < 80,
      )
      .toList();
}

bool _matchesModule(String actual, String canonical) {
  final aliases = _moduleAliases[canonical] ?? [canonical];
  return aliases.contains(actual);
}

const Map<String, List<String>> _moduleAliases = {
  'readingFluency': ['readingFluency', 'reading'],
  'pseudoword': ['pseudoword'],
  'morphology': ['morphology'],
  'visualDiscrimination': ['visualDiscrimination', 'visual_discrimination'],
  'ran': ['ran'],
  'handwriting': ['handwriting', 'writing'],
  'workingMemory': ['workingMemory'],
  'attention': ['attention'],
  'executiveFunction': ['executiveFunction'],
  'multisensory': ['multisensory'],
  'inference': ['inference'],
  'emotional': ['emotional'],
};

class _ActivitySection extends StatelessWidget {
  final String title;

  const _ActivitySection({required this.title});

  @override
  Widget build(BuildContext context) {
    final activities = ActivityService.getActivitiesForCluster(title);

    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppTheme.accentBlue,
            ),
          ),
          const SizedBox(height: 10),
          ...activities.map(
            (act) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF7FAFF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: ListTile(
                  leading: Text(act.icon, style: const TextStyle(fontSize: 24)),
                  title: Text(
                    act.title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(act.description),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyReportState extends StatelessWidget {
  final VoidCallback onBack;

  const _EmptyReportState({required this.onBack});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: AppTheme.accentBlue.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.bar_chart_rounded,
                  size: 38,
                  color: AppTheme.accentBlue,
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'No assessment data yet',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Text(
                'Complete a screening run to see module analysis, risk summaries, and action plan guidance here.',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: Colors.grey.shade700),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                label: const Text('Back to dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
