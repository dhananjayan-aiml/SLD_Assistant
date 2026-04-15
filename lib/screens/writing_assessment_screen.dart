import 'dart:convert';
import 'dart:io';

import 'package:camera/camera.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../screens/report_screen.dart';
import '../services/assessment_service.dart';
import '../services/gemma_service.dart';
import '../services/screening_logic.dart';
import '../utils/app_theme.dart';
import '../utils/route_transitions.dart';

class WritingAssessmentScreen extends StatefulWidget {
  final int userId;
  final Map<String, dynamic> user;

  const WritingAssessmentScreen({
    super.key,
    required this.userId,
    required this.user,
  });

  @override
  State<WritingAssessmentScreen> createState() =>
      _WritingAssessmentScreenState();
}

class _WritingAssessmentScreenState extends State<WritingAssessmentScreen> {
  static const String _targetSentence = 'The cat sat on the mat.';

  final TextEditingController _transcriptionController =
      TextEditingController();
  CameraController? _controller;
  bool _isCameraInitialized = false;
  XFile? _imageFile;
  bool _isAnalyzing = false;

  @override
  void initState() {
    super.initState();
    if (!kIsWeb) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    _transcriptionController.dispose();
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) return;

      _controller = CameraController(cameras.first, ResolutionPreset.medium);
      await _controller!.initialize();
      if (mounted) {
        setState(() => _isCameraInitialized = true);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _isCameraInitialized = false);
      }
    }
  }

  Future<void> _takePicture() async {
    if (_controller == null || !_controller!.value.isInitialized) return;

    try {
      final image = await _controller!.takePicture();
      if (mounted) {
        setState(() => _imageFile = image);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not capture image: $e')));
    }
  }

  Future<void> _pickImage() async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        allowMultiple: false,
        withData: false,
      );
      final path = result?.files.single.path;
      if (path == null || path.isEmpty || !mounted) return;

      setState(() => _imageFile = XFile(path));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not pick image: $e')));
    }
  }

  void _retakePicture() {
    setState(() {
      _imageFile = null;
      _isAnalyzing = false;
      _transcriptionController.clear();
    });
  }

  Future<void> _analyzeWriting() async {
    final transcription = _transcriptionController.text.trim();
    if (_imageFile == null || transcription.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Add a writing photo and enter the response text first.',
          ),
        ),
      );
      return;
    }

    setState(() => _isAnalyzing = true);

    final accuracy = ScreeningLogic.calculateAccuracy(
      _targetSentence,
      transcription,
    );
    final patterns = ScreeningLogic.detectErrorPatterns(
      _targetSentence,
      transcription,
    );
    final aiInsight = await GemmaService().analyzeReading(
      _targetSentence,
      transcription,
      age: widget.user['age'] as int? ?? 8,
      grade: widget.user['grade']?.toString() ?? '3',
      clinicalCues: 'Handwriting transcription and written expression',
    );

    Map<String, dynamic> aiResult;
    try {
      aiResult = jsonDecode(aiInsight) as Map<String, dynamic>;
    } catch (_) {
      aiResult = {'qualitative_insight': aiInsight};
    }

    await AssessmentService().saveResult(
      userId: widget.userId,
      moduleType: 'handwriting',
      accuracy: accuracy,
      fluency: 0.0,
      errorsJson: jsonEncode({
        'patterns': patterns,
        'ai_result': aiResult,
        'image_path': _imageFile!.path,
        'target': _targetSentence,
        'transcription': transcription,
      }),
    );

    if (!mounted) return;

    setState(() => _isAnalyzing = false);
    Navigator.push(
      context,
      buildStandardRoute(
        ReportScreen(userId: widget.userId, user: widget.user),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Writing Assessment')),
      body: Column(
        children: [
          Expanded(
            flex: 3,
            child: Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(24, 24, 24, 12),
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(28),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.16),
                    blurRadius: 22,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(28),
                child: _imageFile != null
                    ? (kIsWeb
                          ? const Center(
                              child: Icon(
                                Icons.image,
                                size: 100,
                                color: Colors.white,
                              ),
                            )
                          : Image.file(
                              File(_imageFile!.path),
                              fit: BoxFit.contain,
                            ))
                    : (_isCameraInitialized
                          ? CameraPreview(_controller!)
                          : const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'Camera preview is unavailable on this device. You can still import a writing photo from storage.',
                                  style: TextStyle(color: Colors.white),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )),
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              ),
              child: ListView(
                children: [
                  Text(
                    'Have the learner write: "$_targetSentence"',
                    style: Theme.of(context).textTheme.bodyLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 20),
                  if (_imageFile == null) ...[
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      alignment: WrapAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _isCameraInitialized ? _takePicture : null,
                          icon: const Icon(Icons.camera_alt),
                          label: const Text('Use Camera'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentGreen,
                            foregroundColor: Colors.white,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _pickImage,
                          icon: const Icon(Icons.photo_library_outlined),
                          label: const Text('Pick Image'),
                        ),
                      ],
                    ),
                  ] else ...[
                    TextField(
                      controller: _transcriptionController,
                      minLines: 3,
                      maxLines: 5,
                      decoration: const InputDecoration(
                        labelText: 'Type what the learner wrote',
                        hintText:
                            'Enter the handwritten response exactly as written',
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _retakePicture,
                          icon: const Icon(Icons.refresh),
                          label: const Text('Retake'),
                        ),
                        ElevatedButton.icon(
                          onPressed: _isAnalyzing ? null : _analyzeWriting,
                          icon: _isAnalyzing
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.check),
                          label: Text(
                            _isAnalyzing ? 'Analyzing...' : 'Analyze',
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.accentGreen,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
