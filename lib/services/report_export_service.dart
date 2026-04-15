import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/assessment_result.dart';
import 'web_download.dart';

class ReportExportService {
  static Future<void> exportToPdf(
    BuildContext context,
    List<AssessmentResultModel> results,
  ) async {
    final summary = generateClinicalReport(results);

    if (kIsWeb) {
      downloadTextFile(
        filename: 'sld_report_${DateTime.now().millisecondsSinceEpoch}.txt',
        content: summary,
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report downloaded as a text file.'),
            backgroundColor: Colors.green,
          ),
        );
      }
      return;
    }

    try {
      final pdfBytes = await _buildPdf(results);
      final directory = await getApplicationDocumentsDirectory();
      final fileName = 'sld_report_${DateTime.now().millisecondsSinceEpoch}.pdf';
      final file = File(p.join(directory.path, fileName));
      await file.writeAsBytes(pdfBytes, flush: true);

      await Printing.sharePdf(bytes: pdfBytes, filename: fileName);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF saved to ${file.path}')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF export failed: $e')),
        );
      }
    }
  }

  static Future<Uint8List> _buildPdf(List<AssessmentResultModel> results) async {
    final pdf = pw.Document();
    final sorted = List<AssessmentResultModel>.from(results)
      ..sort((a, b) => b.accuracy.compareTo(a.accuracy));
    final recentResults = List<AssessmentResultModel>.from(results)
        .reversed
        .take(5)
        .toList()
      ..sort((a, b) => b.accuracy.compareTo(a.accuracy));

    final avgAccuracy =
        results.map((e) => e.accuracy).reduce((a, b) => a + b) / results.length;
    final avgFluency =
        results.map((e) => e.fluencyScore).reduce((a, b) => a + b) /
        results.length;
    final riskLabel = _riskLabel(avgAccuracy);
    final riskNarrative = avgAccuracy < 60
        ? 'Elevated concern'
        : avgAccuracy < 80
        ? 'Monitor and support'
        : 'Broadly within expected range';
    final lowResults = results.where((r) => r.accuracy < 80).toList();
    final narrativeText = _buildNarrative(
      avgAccuracy: avgAccuracy,
      lowResults: lowResults,
      riskLabel: riskLabel,
      riskNarrative: riskNarrative,
    );
    final nextSteps = _buildNextSteps(lowResults, avgAccuracy);

    pdf.addPage(
      pw.MultiPage(
        maxPages: 100,
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          theme: pw.ThemeData.withFont(
            base: await PdfGoogleFonts.openSansRegular(),
            bold: await PdfGoogleFonts.openSansBold(),
          ),
        ),
        header: (context) => pw.Container(
          padding: const pw.EdgeInsets.only(bottom: 10),
          decoration: const pw.BoxDecoration(
            border: pw.Border(bottom: pw.BorderSide(color: PdfColors.grey300)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    'SLD Clinical Summary',
                    style: pw.TextStyle(
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.SizedBox(height: 2),
                  pw.Text(
                    'Bannari Amman Institute of Technology',
                    style: const pw.TextStyle(fontSize: 10),
                  ),
                ],
              ),
              pw.Text(
                DateTime.now().toIso8601String().split('T').first,
                style: const pw.TextStyle(fontSize: 10),
              ),
            ],
          ),
        ),
        footer: (context) => pw.Align(
          alignment: pw.Alignment.centerRight,
          child: pw.Text(
            'Page ${context.pageNumber} of ${context.pagesCount}',
            style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
          ),
        ),
        build: (context) => [
          _section(
            title: 'Overview',
            child: pw.Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _statCard('Modules reviewed', results.length.toString()),
                _statCard('Mean accuracy', '${avgAccuracy.toStringAsFixed(1)}%'),
                _statCard('Mean fluency', '${avgFluency.toStringAsFixed(1)}s'),
                _statCard('Risk level', riskLabel),
              ],
            ),
          ),
          _section(
            title: 'Key findings',
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  'Strongest module: ${_formatModuleName(sorted.first.moduleType)} (${sorted.first.accuracy.toStringAsFixed(1)}%)',
                ),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Lowest module: ${_formatModuleName(sorted.last.moduleType)} (${sorted.last.accuracy.toStringAsFixed(1)}%)',
                ),
                pw.SizedBox(height: 6),
                pw.Text('Interpretation: $riskNarrative'),
                pw.SizedBox(height: 6),
                pw.Text(
                  'Modules below 80%: ${lowResults.isEmpty ? 'None' : lowResults.length}',
                ),
              ],
            ),
          ),
          _section(
            title: 'Clinical narrative',
            child: pw.Text(narrativeText),
          ),
          if (results.length > recentResults.length)
            _section(
              title: 'Recent results',
              child: pw.Text(
                'Showing the most recent ${recentResults.length} results in the PDF to keep the report compact. The in-app report still retains the full result history.',
              ),
            ),
          _section(
            title: 'Recent results',
            child: pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: PdfColors.grey300),
              headerStyle: pw.TextStyle(
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.white,
                fontSize: 10,
              ),
              headerDecoration: const pw.BoxDecoration(
                color: PdfColors.blueGrey800,
              ),
              cellAlignment: pw.Alignment.centerLeft,
              cellStyle: const pw.TextStyle(fontSize: 9),
              columnWidths: {
                0: const pw.FlexColumnWidth(2.2),
                1: const pw.FlexColumnWidth(0.9),
                2: const pw.FlexColumnWidth(0.9),
                3: const pw.FlexColumnWidth(2.0),
              },
              headers: const ['Module', 'Accuracy', 'Fluency', 'Insight'],
              data: recentResults
                  .map(
                    (res) => [
                      _formatModuleName(res.moduleType),
                      '${res.accuracy.toStringAsFixed(1)}%',
                      res.fluencyScore > 0
                          ? '${res.fluencyScore.toStringAsFixed(1)}s'
                          : '-',
                      _shortText(_moduleInsight(res), 58),
                    ],
                  )
                  .toList(),
            ),
          ),
          _section(
            title: 'Recommended next steps',
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: nextSteps
                  .map(
                    (step) => pw.Padding(
                      padding: const pw.EdgeInsets.only(bottom: 4),
                      child: pw.Text('• $step'),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );

    return pdf.save();
  }

  static pw.Widget _section({
    required String title,
    required pw.Widget child,
  }) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 16),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            title,
            style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          child,
        ],
      ),
    );
  }

  static pw.Widget _statCard(String label, String value) {
    return pw.Container(
      width: 120,
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: PdfColors.grey100,
        borderRadius: pw.BorderRadius.circular(10),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 9)),
          pw.SizedBox(height: 4),
          pw.Text(
            value,
            style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold),
          ),
        ],
      ),
    );
  }

  static String generateClinicalReport(List<AssessmentResultModel> results) {
    if (results.isEmpty) {
      return 'SLD CLINICAL SUMMARY\n\nNo assessment results were available for reporting.';
    }

    final sorted = List<AssessmentResultModel>.from(results)
      ..sort((a, b) => b.accuracy.compareTo(a.accuracy));
    final avgAccuracy =
        results.map((e) => e.accuracy).reduce((a, b) => a + b) / results.length;
    final avgFluency =
        results.map((e) => e.fluencyScore).reduce((a, b) => a + b) /
        results.length;
    final riskLabel = _riskLabel(avgAccuracy);
    final riskNarrative = avgAccuracy < 60
        ? 'Elevated concern'
        : avgAccuracy < 80
        ? 'Monitor and support'
        : 'Broadly within expected range';
    final strongest = sorted.first;
    final weakest = sorted.last;
    final lowResults = results.where((r) => r.accuracy < 80).toList();

    final buffer = StringBuffer();
    buffer.writeln('SLD CLINICAL SUMMARY');
    buffer.writeln('============================');
    buffer.writeln('Learner: ${results.first.userId}');
    buffer.writeln('Modules reviewed: ${results.length}');
    buffer.writeln('Mean accuracy: ${avgAccuracy.toStringAsFixed(1)}%');
    buffer.writeln('Mean fluency: ${avgFluency.toStringAsFixed(1)}s');
    buffer.writeln('Screening level: $riskLabel');
    buffer.writeln('Interpretation: $riskNarrative');
    buffer.writeln();
    buffer.writeln('KEY FINDINGS');
    buffer.writeln('------------');
    buffer.writeln(
      'Strongest module: ${_formatModuleName(strongest.moduleType)} (${strongest.accuracy.toInt()}%)',
    );
    buffer.writeln(
      'Lowest module: ${_formatModuleName(weakest.moduleType)} (${weakest.accuracy.toInt()}%)',
    );
    buffer.writeln(
      'Modules below 80%: ${lowResults.isEmpty ? 'None' : lowResults.length.toString()}',
    );
    buffer.writeln();
    buffer.writeln('CLINICAL NARRATIVE');
    buffer.writeln('------------------');
    buffer.writeln(
      _buildNarrative(
        avgAccuracy: avgAccuracy,
        lowResults: lowResults,
        riskLabel: riskLabel,
        riskNarrative: riskNarrative,
      ),
    );
    buffer.writeln();
    buffer.writeln('MODULE REVIEW');
    buffer.writeln('------------');
    for (final res in sorted) {
      buffer.writeln(_formatModuleName(res.moduleType));
      buffer.writeln('Accuracy: ${res.accuracy.toStringAsFixed(1)}%');
      if (res.fluencyScore > 0) {
        buffer.writeln('Time/fluency: ${res.fluencyScore.toStringAsFixed(1)}s');
      }
      buffer.writeln('Insight: ${_moduleInsight(res)}');
      buffer.writeln('Next step: ${_moduleRecommendation(res)}');
      buffer.writeln('---');
    }
    buffer.writeln();
    buffer.writeln('RECOMMENDED NEXT STEPS');
    buffer.writeln('----------------------');
    for (final step in _buildNextSteps(lowResults, avgAccuracy)) {
      buffer.writeln('- $step');
    }

    return buffer.toString().trimRight();
  }

  static String _buildNarrative({
    required double avgAccuracy,
    required List<AssessmentResultModel> lowResults,
    required String riskLabel,
    required String riskNarrative,
  }) {
    final repeatedLow = _moduleFrequency(lowResults);
    final patternText = repeatedLow.isEmpty
        ? 'No repeated low modules were identified.'
        : 'Repeated lower scores were seen most often in ${repeatedLow.entries.first.key}.';

    return 'Overall performance was ${avgAccuracy.toStringAsFixed(1)}% and is classified as $riskNarrative ($riskLabel risk). '
        '$patternText '
        'This summary should be used as a screening guide, not a diagnosis, and reviewed alongside teacher and family observations.';
  }

  static List<String> _buildNextSteps(
    List<AssessmentResultModel> lowResults,
    double avgAccuracy,
  ) {
    final steps = <String>[];
    if (avgAccuracy < 60) {
      steps.add('Prioritize a focused follow-up screening with higher support.');
      steps.add('Repeat the weakest module with guided prompts and shorter items.');
    } else if (avgAccuracy < 80) {
      steps.add('Provide targeted practice in the lowest-scoring cluster.');
      steps.add('Retest after short intervention to check stability.');
    } else {
      steps.add('Continue with progressively harder tasks to confirm consistency.');
    }

    if (lowResults.any(
      (r) =>
          _matchesModule(r.moduleType, 'readingFluency') ||
          _matchesModule(r.moduleType, 'pseudoword'),
    )) {
      steps.add('Add phonics, decoding, and oral reading practice.');
    }
    if (lowResults.any(
      (r) =>
          _matchesModule(r.moduleType, 'visualDiscrimination') ||
          _matchesModule(r.moduleType, 'handwriting'),
    )) {
      steps.add('Include visual-motor and handwriting warm-ups.');
    }
    if (lowResults.any(
      (r) =>
          _matchesModule(r.moduleType, 'attention') ||
          _matchesModule(r.moduleType, 'workingMemory'),
    )) {
      steps.add('Use short, timed attention and memory drills with immediate feedback.');
    }

    return steps;
  }

  static Map<String, int> _moduleFrequency(List<AssessmentResultModel> results) {
    final counts = <String, int>{};
    for (final result in results) {
      final key = _clusterKey(result.moduleType);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    return counts;
  }

  static String _clusterKey(String moduleType) {
    if (_matchesModule(moduleType, 'readingFluency') ||
        _matchesModule(moduleType, 'pseudoword') ||
        _matchesModule(moduleType, 'morphology') ||
        _matchesModule(moduleType, 'inference')) {
      return 'Literacy';
    }
    if (_matchesModule(moduleType, 'visualDiscrimination') ||
        _matchesModule(moduleType, 'ran') ||
        _matchesModule(moduleType, 'handwriting')) {
      return 'Visual and motor';
    }
    if (_matchesModule(moduleType, 'workingMemory') ||
        _matchesModule(moduleType, 'attention') ||
        _matchesModule(moduleType, 'executiveFunction') ||
        _matchesModule(moduleType, 'multisensory')) {
      return 'Executive';
    }
    return 'Affect and self-check';
  }

  static String _riskLabel(double avgAccuracy) {
    if (avgAccuracy < 60) return 'High';
    if (avgAccuracy < 80) return 'Moderate';
    return 'Low';
  }

  static String _shortText(String input, int maxLength) {
    if (input.length <= maxLength) return input;
    return '${input.substring(0, maxLength - 1)}…';
  }

  static String? _extractJsonObject(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return null;
    final start = trimmed.indexOf('{');
    final end = trimmed.lastIndexOf('}');
    if (start >= 0 && end > start) {
      return trimmed.substring(start, end + 1);
    }
    return null;
  }

  static Map<String, dynamic>? _tryParseJsonMap(String raw) {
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

  static Map<String, dynamic> _fallbackAiResult(AssessmentResultModel result) {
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
      'qualitative_insight': _moduleInsight(result),
      'recommendation': _moduleRecommendation(result),
      'action_plan': _moduleActionPlan(result),
    };
  }

  static Map<String, dynamic>? _extractAiResult(AssessmentResultModel result) {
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

  static String _formatModuleName(String moduleType) {
    final withSpaces = moduleType
        .replaceAll('_', ' ')
        .replaceAllMapped(
          RegExp(r'([a-z])([A-Z])'),
          (match) => '${match.group(1)} ${match.group(2)}',
        );
    final normalized = withSpaces.trim();
    if (normalized.isEmpty) return moduleType;
    return normalized[0].toUpperCase() + normalized.substring(1);
  }

  static bool _matchesModule(String moduleType, String expected) {
    return moduleType.toLowerCase() == expected.toLowerCase() ||
        moduleType
            .replaceAll('_', '')
            .toLowerCase()
            .contains(expected.toLowerCase());
  }

  static String _moduleInsight(AssessmentResultModel result) {
    final aiRes = _extractAiResult(result);
    final insight = aiRes?['qualitative_insight']?.toString().trim();
    if (insight != null && insight.isNotEmpty) return insight;

    final label = _formatModuleName(result.moduleType);
    final accuracy = result.accuracy;
    if (accuracy >= 90) {
      return '$label is performing strongly with only minor variation.';
    }
    if (accuracy >= 75) {
      return '$label is partially stable, but consistency still needs to improve.';
    }
    return '$label shows a clear vulnerability that needs structured practice and review.';
  }

  static String _moduleRecommendation(AssessmentResultModel result) {
    final aiRes = _extractAiResult(result);
    final recommendation = aiRes?['recommendation']?.toString().trim();
    if (recommendation != null && recommendation.isNotEmpty) return recommendation;

    final module = result.moduleType.toLowerCase();
    final accuracy = result.accuracy;
    if (_matchesModule(module, 'readingFluency') ||
        _matchesModule(module, 'pseudoword')) {
      return accuracy >= 80
          ? 'Increase decoding difficulty gradually to confirm automaticity.'
          : 'Use short decoding drills, sound blending, and repeated oral reading.';
    }
    if (_matchesModule(module, 'handwriting')) {
      return accuracy >= 80
          ? 'Continue with shorter handwriting tasks and confirm speed stability.'
          : 'Use copying, tracing, and spacing practice before repeating the task.';
    }
    if (_matchesModule(module, 'visualDiscrimination') ||
        _matchesModule(module, 'ran')) {
      return accuracy >= 80
          ? 'Keep the pace brisk and move to slightly denser stimulus sets.'
          : 'Use visual scan and naming bursts with fewer items per round.';
    }
    if (_matchesModule(module, 'attention') ||
        _matchesModule(module, 'workingMemory') ||
        _matchesModule(module, 'executiveFunction') ||
        _matchesModule(module, 'multisensory')) {
      return accuracy >= 80
          ? 'Add one harder rule or one extra item to verify stability.'
          : 'Use brief, guided tasks with chunking and immediate feedback.';
    }
    if (_matchesModule(module, 'morphology') ||
        _matchesModule(module, 'inference')) {
      return accuracy >= 80
          ? 'Move to more complex language items to confirm transfer.'
          : 'Use explicit vocabulary and guided sentence completion practice.';
    }
    return accuracy >= 80
        ? 'Continue with a slightly more demanding version of the task.'
        : 'Repeat with clearer directions and a smaller response set.';
  }

  static List<String> _moduleActionPlan(AssessmentResultModel result) {
    final module = result.moduleType.toLowerCase();
    final accuracy = result.accuracy;
    if (_matchesModule(module, 'readingFluency') ||
        _matchesModule(module, 'pseudoword')) {
      return [
        'Repeat with a fresh decoding item that changes the sound pattern.',
        'Use oral reading or chunk-building rather than the same prompt shape.',
        accuracy >= 80
            ? 'Increase complexity slightly to confirm automaticity.'
            : 'Keep the next item short and more guided.',
      ];
    }
    if (_matchesModule(module, 'handwriting')) {
      return [
        'Use a new copy sentence with different letter shapes.',
        'Check spacing, line use, and letter formation on the next pass.',
        accuracy >= 80
            ? 'Increase copy speed slightly to confirm stability.'
            : 'Retest with tracing or guided copying first.',
      ];
    }
    if (_matchesModule(module, 'visualDiscrimination') ||
        _matchesModule(module, 'ran')) {
      return [
        'Switch to a new symbol or naming set to avoid repetition.',
        'Keep the round brief, then increase density only if stable.',
        accuracy >= 80
            ? 'Move to a denser confirmation round.'
            : 'Use fewer items and clearer scan cues.',
      ];
    }
    if (_matchesModule(module, 'attention') ||
        _matchesModule(module, 'workingMemory') ||
        _matchesModule(module, 'executiveFunction') ||
        _matchesModule(module, 'multisensory')) {
      return [
        'Present one rule at a time and check whether it is retained.',
        'Add one fresh step or one more item to verify stability.',
        accuracy >= 80
            ? 'Increase the challenge slightly to confirm carryover.'
            : 'Keep the next task short and chunked.',
      ];
    }
    if (_matchesModule(module, 'morphology') ||
        _matchesModule(module, 'inference')) {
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
}
