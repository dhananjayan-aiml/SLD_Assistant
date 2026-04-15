import 'package:flutter/services.dart';

class KnowledgeService {
  static final KnowledgeService _instance = KnowledgeService._internal();
  factory KnowledgeService() => _instance;
  KnowledgeService._internal();

  String? _cachedKnowledge;

  Future<String> _getKnowledgeBase() async {
    if (_cachedKnowledge != null) return _cachedKnowledge!;
    try {
      _cachedKnowledge = await rootBundle.loadString('assets/data/clinical_knowledge.md');
    } catch (e) {
      _cachedKnowledge = "Standard SLD screening guidelines apply.";
    }
    return _cachedKnowledge!;
  }

  /// Simple keyword-based retrieval for RAG
  Future<String> getTailoredContext(String category) async {
    final kb = await _getKnowledgeBase();
    final sections = kb.split('##');
    
    // Find the section most relevant to the category keyword
    for (var section in sections) {
      if (section.toLowerCase().contains(category.toLowerCase())) {
        return "Clinical Reference for $category: \n${section.trim()}";
      }
    }
    
    return "Standard clinical markers for $category should be used.";
  }
}
