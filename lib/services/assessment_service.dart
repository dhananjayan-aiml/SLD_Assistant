import 'package:flutter/foundation.dart';
import 'package:sld_assistant/models/assessment_result.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path/path.dart';

class AssessmentService {
  static final AssessmentService _instance = AssessmentService._internal();
  factory AssessmentService() => _instance;
  AssessmentService._internal();

  static Database? _database;
  
  // In-memory mock storage for web
  final List<Map<String, dynamic>> _mockUsers = [
    {'id': 1, 'name': 'Demo User', 'age': 8, 'grade': '3rd Grade', 'created_at': '2026-02-21T10:00:00Z'}
  ];
  final List<Map<String, dynamic>> _mockResults = [];

  Future<Database> get database async {
    if (kIsWeb) throw UnsupportedError("Database not supported on web. Use mock methods.");
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    String path = join(await getDatabasesPath(), 'sld_assessment.db');
    return await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        // Table for Users
        await db.execute('''
          CREATE TABLE users(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT,
            age INTEGER,
            grade TEXT,
            created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
          )
        ''');

        // Table for Assessment Results
        await db.execute('''
          CREATE TABLE results(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            user_id INTEGER,
            module_type TEXT, -- 'reading' or 'writing'
            accuracy REAL,
            fluency_score REAL,
            errors_json TEXT, -- detailed error breakdown
            date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
            FOREIGN KEY(user_id) REFERENCES users(id)
          )
        ''');
      },
    );
  }

  // --- User Operations ---

  Future<int> registerUser(String name, int age, String grade) async {
    if (kIsWeb) {
      final newUser = {
        'id': _mockUsers.length + 1,
        'name': name,
        'age': age,
        'grade': grade,
        'created_at': DateTime.now().toIso8601String(),
      };
      _mockUsers.add(newUser);
      return newUser['id'] as int;
    }

    final db = await database;
    return await db.insert('users', {
      'name': name,
      'age': age,
      'grade': grade,
    });
  }

  Future<List<Map<String, dynamic>>> getUsers() async {
    if (kIsWeb) return List.from(_mockUsers);
    
    final db = await database;
    return await db.query('users', orderBy: 'id DESC');
  }

  Future<void> deleteUser(int userId) async {
    if (kIsWeb) {
      _mockUsers.removeWhere((user) => user['id'] == userId);
      _mockResults.removeWhere((result) => result['user_id'] == userId);
      return;
    }

    final db = await database;
    await db.transaction((txn) async {
      await txn.delete(
        'results',
        where: 'user_id = ?',
        whereArgs: [userId],
      );
      await txn.delete(
        'users',
        where: 'id = ?',
        whereArgs: [userId],
      );
    });
  }

  // --- Result Operations ---

  Future<int> saveResult({
    required int userId,
    required String moduleType,
    required double accuracy,
    required double fluency,
    required String errorsJson,
  }) async {
    if (kIsWeb) {
      final newResult = {
        'id': _mockResults.length + 1,
        'user_id': userId,
        'module_type': moduleType,
        'accuracy': accuracy,
        'fluency_score': fluency,
        'errors_json': errorsJson,
        'date': DateTime.now().toIso8601String(),
      };
      _mockResults.add(newResult);
      return newResult['id'] as int;
    }

    final db = await database;
    return await db.insert('results', {
      'user_id': userId,
      'module_type': moduleType,
      'accuracy': accuracy,
      'fluency_score': fluency,
      'errors_json': errorsJson,
    });
  }
  Future<List<AssessmentResultModel>> getResultsForUser(int userId) async {
    if (kIsWeb) {
      final userResults = _mockResults.where((r) => r['user_id'] == userId).toList();
      return userResults.map((r) => AssessmentResultModel.fromMap(r)).toList();
    }

    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      'results',
      where: 'user_id = ?',
      whereArgs: [userId],
      orderBy: 'date DESC',
    );

    return List.generate(maps.length, (i) {
      return AssessmentResultModel.fromMap(maps[i]);
    });
  }
}
