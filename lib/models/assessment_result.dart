import 'dart:convert';

class AssessmentResultModel {
  final int? id;
  final int userId;
  final String moduleType;
  final double accuracy;
  final double fluencyScore;
  final Map<String, dynamic> errors;
  final DateTime? date;

  AssessmentResultModel({
    this.id,
    required this.userId,
    required this.moduleType,
    required this.accuracy,
    required this.fluencyScore,
    required this.errors,
    this.date,
  });

  Map<String, dynamic> toMap() {
    return {
      'user_id': userId,
      'module_type': moduleType,
      'accuracy': accuracy,
      'fluency_score': fluencyScore,
      'errors_json': jsonEncode(errors),
    };
  }

  factory AssessmentResultModel.fromMap(Map<String, dynamic> map) {
    final rawErrors = map['errors_json'];
    Map<String, dynamic> parsedErrors;

    if (rawErrors is String && rawErrors.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawErrors);
        parsedErrors = decoded is Map<String, dynamic>
            ? decoded
            : {'raw': decoded};
      } catch (_) {
        parsedErrors = {'raw': rawErrors};
      }
    } else if (rawErrors is Map<String, dynamic>) {
      parsedErrors = rawErrors;
    } else {
      parsedErrors = {};
    }

    final rawDate = map['date'];

    return AssessmentResultModel(
      id: map['id'],
      userId: map['user_id'],
      moduleType: map['module_type'],
      accuracy: (map['accuracy'] as num?)?.toDouble() ?? 0.0,
      fluencyScore: (map['fluency_score'] as num?)?.toDouble() ?? 0.0,
      errors: parsedErrors,
      date: rawDate == null ? null : DateTime.tryParse(rawDate.toString()),
    );
  }
}
